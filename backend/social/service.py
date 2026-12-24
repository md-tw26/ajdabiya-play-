"""Writing posts and comments, and everything people do to them."""

from datetime import timedelta

from django.db import transaction
from django.utils import timezone

from accounts.models import FollowState, User
from accounts.social_graph import may_see_posts_of
from core.errors import ApiError, conflict, forbidden, not_found
from core.text import hashtags, mentions, normalize
from notifications.models import NoticeKind
from notifications.service import notify, settle
from realtime import live
from social.models import (
    Answer,
    Comment,
    CommentLike,
    PollOption,
    PollVote,
    Post,
    PostHide,
    PostKind,
    PostLike,
    PostResult,
    PostSave,
    PostShare,
    PostTag,
    Recruit,
    RecruitRequest,
)
from uploads import service as uploads
from uploads.models import UploadKind
from venues.models import Venue

STORY_LIFE = timedelta(hours=24)
MEDIA_OF = {PostKind.IMAGE: UploadKind.IMAGE, PostKind.HIGHLIGHT: UploadKind.VIDEO}


def find(post_id, viewer: User | None) -> Post:
    post = Post.objects.select_related("author").filter(id=post_id, removed_at=None).first()
    if post is None or not post.author.is_active or not may_see_posts_of(viewer, post.author):
        raise not_found("post")
    return post


# --------------------------------------------------------------- writing ----


def _set_tags(post: Post) -> None:
    post.tags.all().delete()
    tags = {normalize(t): t for t in hashtags(post.text)}
    PostTag.objects.bulk_create(
        [PostTag(post=post, tag=t[:80], key=k[:80], created_at=post.created_at) for k, t in tags.items() if k]
    )


def _tell_mentioned(author: User, text: str, ref, already=()) -> None:
    names = mentions(text)[:10]
    if names:
        for user in User.objects.filter(username__iregex=r"^(" + "|".join(map(_literal, names)) + r")$"):
            if user.id not in already:
                notify(
                    user.id,
                    NoticeKind.MENTION,
                    "أشار إليك",
                    "mentioned you",
                    actor=author,
                    ref_type="post",
                    ref=ref,
                )


def _literal(name: str) -> str:
    return name.replace(".", r"\.")


@transaction.atomic
def publish(author: User, form: dict) -> Post:
    kind = form["kind"]
    if kind == PostKind.TEXT and not form["text"].strip():
        raise ApiError("empty_post", "Write something first.")
    media = None
    if kind in MEDIA_OF:  # a photo post needs a photo, a clip post a clip
        media = uploads.mine(author, form.get("media_id"), MEDIA_OF[kind])
        if media is None:
            raise ApiError("upload_missing", "The photo or clip is missing.")
    now = timezone.now()
    post = Post.objects.create(
        author=author,
        kind=kind,
        text=form["text"].strip(),
        media=media,
        art=form.get("art") or 0,
        poll_ends_at=now + timedelta(days=form["poll_days"]) if kind == PostKind.POLL else None,
    )
    if kind == PostKind.POLL:
        options = [o.strip() for o in form.get("poll_options") or [] if o.strip()]
        if not 2 <= len(options) <= 4 or not post.text:
            raise ApiError("bad_poll", "A poll needs a question and two to four answers.")
        PollOption.objects.bulk_create(
            [PollOption(post=post, position=i, text=o[:80]) for i, o in enumerate(options)]
        )
    elif kind == PostKind.RECRUIT:
        card = form.get("recruit") or {}
        venue = Venue.objects.filter(id=card.get("venue_id"), state="active").first()
        if venue is None or card["at"] <= now:
            raise ApiError("bad_recruit", "Choose a pitch and a time that has not passed.")
        Recruit.objects.create(
            post=post,
            position=card["position"],
            spots=card["spots"],
            at=card["at"],
            venue=venue,
            price=card["price"],
        )
    elif kind == PostKind.RESULT:
        card = form.get("result") or {}
        if not card:
            raise ApiError("bad_result", "The score is missing.")
        PostResult.objects.create(
            post=post,
            team_a=card["team_a"].strip(),
            team_b=card["team_b"].strip(),
            score_a=card["score_a"],
            score_b=card["score_b"],
            mvp=User.objects.filter(id=card.get("mvp_id")).first() if card.get("mvp_id") else None,
            venue=Venue.objects.filter(id=card.get("venue_id")).first() if card.get("venue_id") else None,
        )
    _set_tags(post)
    _tell_mentioned(author, post.text, post.id)
    if author.private_account:
        friends = author.follower_links.filter(state=FollowState.ACCEPTED).values_list(
            "follower_id", flat=True
        )
        live.changed("feed", users=[author.id, *friends], id=post.id, by=author.id)
    else:
        live.changed("feed", id=post.id, by=author.id)
    return post


@transaction.atomic
def edit(post: Post, user: User, text: str) -> None:
    if post.author_id != user.id:
        raise forbidden()
    if post.kind == PostKind.TEXT and not text.strip():
        raise ApiError("empty_post", "Write something first.")
    post.text = text.strip()
    post.edited_at = timezone.now()
    post.save()
    _set_tags(post)


def delete(post: Post, user: User) -> None:
    if post.author_id != user.id and not user.is_staff:
        raise forbidden()
    post.delete()


# ---------------------------------------------------------- like and save ----

_MARKS = {"like": PostLike, "save": PostSave, "hide": PostHide}


@transaction.atomic
def mark(post: Post, user: User, what: str, on: bool) -> None:
    """Likes, saves or hides a post, or takes it back. Safe to repeat."""
    model = _MARKS[what]
    if not on:
        model.objects.filter(post=post, user=user).delete()
        return
    _, made = model.objects.get_or_create(post=post, user=user)
    if made and what == "like":
        notify(
            post.author_id,
            NoticeKind.LIKE,
            "أعجبه منشورك",
            "liked your post",
            actor=user,
            ref_type="post",
            ref=post.id,
        )


def share(post: Post, user: User) -> None:
    PostShare.objects.create(post=post, user=user)


@transaction.atomic
def vote(post: Post, user: User, option_id) -> None:
    if post.kind != PostKind.POLL or not post.poll_ends_at or post.poll_ends_at <= timezone.now():
        raise conflict("poll_closed", "This poll is over.")
    option = post.options.filter(id=option_id).first()
    if option is None:
        raise not_found("answer")
    _, made = PollVote.objects.get_or_create(post=post, user=user, defaults={"option": option})
    if not made:
        raise conflict("already_voted", "You voted in this poll.")


# --------------------------------------------------------- player wanted ----


@transaction.atomic
def ask_to_join(post: Post, user: User, on: bool) -> None:
    recruit = Recruit.objects.select_for_update().filter(post=post).first()
    if recruit is None:
        raise not_found("post")
    mine = recruit.requests.filter(user=user).first()
    if not on:
        if mine and mine.state == Answer.PENDING:
            settle("recruit", mine.id, accepted=False)
            mine.delete()
        return
    if post.author_id == user.id:
        raise ApiError("invalid", "This is your own post.")
    if mine:
        return
    if recruit.at <= timezone.now():
        raise conflict("closed", "This match has started.")
    if recruit.requests.filter(state=Answer.ACCEPTED).count() >= recruit.spots:
        raise conflict("full", "All places are taken.")
    row = RecruitRequest.objects.create(recruit=recruit, user=user)
    notify(
        post.author_id,
        NoticeKind.JOIN,
        "يريد الانضمام إلى مباراتك",
        "wants to join your match",
        actor=user,
        ref_type="recruit",
        ref=row.id,
        actionable=True,
    )


@transaction.atomic
def answer_join(request_id, user: User, *, accept: bool) -> None:
    row = RecruitRequest.objects.select_related("recruit__post", "user").filter(id=request_id).first()
    if row is None or row.recruit.post.author_id != user.id or row.state != Answer.PENDING:
        raise not_found("request")
    recruit = Recruit.objects.select_for_update().get(pk=row.recruit_id)
    if accept and recruit.requests.filter(state=Answer.ACCEPTED).count() >= recruit.spots:
        raise conflict("full", "All places are taken.")
    row.state = Answer.ACCEPTED if accept else Answer.DECLINED
    row.save(update_fields=["state"])
    settle("recruit", row.id, accepted=accept, user_id=user.id)
    notify(
        row.user_id,
        NoticeKind.JOIN,
        "قبل طلبك للانضمام" if accept else "اعتذر عن طلبك للانضمام",
        "accepted your request to join" if accept else "declined your request to join",
        actor=user,
        ref_type="post",
        ref=recruit.post_id,
    )
    live.changed("post", users=[row.user_id, user.id], id=recruit.post_id)


# -------------------------------------------------------------- comments ----


@transaction.atomic
def comment(post: Post, user: User, text: str, parent_id=None) -> Comment:
    """Answers sit one level deep: answering an answer answers its parent."""
    text = text.strip()
    if not text:
        raise ApiError("empty_comment", "Write something first.")
    parent = None
    if parent_id:
        parent = Comment.objects.filter(id=parent_id, post=post).select_related("parent").first()
        if parent is None:
            raise not_found("comment")
        parent = parent.parent or parent
    row = Comment.objects.create(post=post, author=user, text=text, parent=parent)
    told = {user.id}
    if parent and parent.author_id not in told:
        notify(
            parent.author_id,
            NoticeKind.COMMENT,
            f"رد على تعليقك: «{text[:60]}»",
            f"replied to your comment: “{text[:60]}”",
            actor=user,
            ref_type="post",
            ref=post.id,
        )
        told.add(parent.author_id)
    if post.author_id not in told:
        notify(
            post.author_id,
            NoticeKind.COMMENT,
            f"علّق: «{text[:60]}»",
            f"commented: “{text[:60]}”",
            actor=user,
            ref_type="post",
            ref=post.id,
        )
        told.add(post.author_id)
    _tell_mentioned(user, text, post.id, already=told)
    return row


@transaction.atomic
def like_comment(row: Comment, user: User, on: bool) -> None:
    if on:
        CommentLike.objects.get_or_create(comment=row, user=user)
    else:
        CommentLike.objects.filter(comment=row, user=user).delete()


def delete_comment(row: Comment, user: User) -> None:
    if user.id not in (row.author_id, row.post.author_id) and not user.is_staff:
        raise forbidden()
    row.delete()
