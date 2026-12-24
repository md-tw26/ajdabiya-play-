"""Which posts a person may see, and how a post looks to them."""

from django.db.models import Count, Exists, OuterRef, Prefetch, Q, Subquery, Value
from django.db.models.functions import Coalesce
from django.utils import timezone

from accounts.models import Follow, FollowState, User
from accounts.social_graph import hidden_from
from core.bundle import Bundle
from social.models import (
    Answer,
    Comment,
    PollOption,
    PollVote,
    Post,
    PostKind,
    PostLike,
    PostSave,
    PostShare,
    PostTag,
    RecruitRequest,
)

FILTERS = {
    "recruit": PostKind.RECRUIT,
    "results": PostKind.RESULT,
    "polls": PostKind.POLL,
}


def _total(model) -> Coalesce:
    rows = model.objects.filter(post=OuterRef("pk")).order_by().values("post").annotate(n=Count("pk"))
    return Coalesce(Subquery(rows.values("n")), 0)


def visible_posts(viewer: User | None):
    """Every post this viewer is allowed to see, with its counters."""
    posts = Post.objects.filter(removed_at=None, author__is_active=True)
    public = Q(author__private_account=False)
    if viewer:
        friends = Follow.objects.filter(follower=viewer, state=FollowState.ACCEPTED).values("followed_id")
        posts = posts.filter(public | Q(author=viewer) | Q(author_id__in=friends))
        posts = posts.exclude(author_id__in=hidden_from(viewer))
        liked = Exists(PostLike.objects.filter(post=OuterRef("pk"), user=viewer))
        saved = Exists(PostSave.objects.filter(post=OuterRef("pk"), user=viewer))
    else:
        posts, liked, saved = posts.filter(public), Value(False), Value(False)
    options = PollOption.objects.annotate(n=Count("votes")).order_by("position")
    return (
        posts.annotate(
            n_likes=_total(PostLike),
            n_comments=_total(Comment),
            n_shares=_total(PostShare),
            liked=liked,
            saved=saved,
        )
        .select_related("media", "recruit", "result")
        .prefetch_related(Prefetch("options", queryset=options))
    )


def home(viewer: User | None, name: str):
    posts = visible_posts(viewer)
    if viewer:
        posts = posts.exclude(posthides__user=viewer)
    if name == "following" and viewer:
        friends = Follow.objects.filter(follower=viewer, state=FollowState.ACCEPTED).values("followed_id")
        posts = posts.filter(Q(author_id__in=friends) | Q(author=viewer))
    elif name in FILTERS:
        posts = posts.filter(kind=FILTERS[name])
    return posts


def present_posts(posts: list[Post], bundle: Bundle) -> list[dict]:
    """Presents a page of posts; votes and requests are fetched once for all."""
    viewer = bundle.viewer
    polls = [p.id for p in posts if p.kind == PostKind.POLL]
    wanted = [p.id for p in posts if p.kind == PostKind.RECRUIT]
    votes, asked = {}, {}
    if viewer and polls:
        rows = PollVote.objects.filter(post_id__in=polls, user=viewer)
        votes = dict(rows.values_list("post_id", "option_id"))
    if viewer and wanted:
        rows = RecruitRequest.objects.filter(recruit_id__in=wanted, user=viewer)
        asked = dict(rows.values_list("recruit_id", "state"))
    joined = {}
    if wanted:
        rows = RecruitRequest.objects.filter(recruit_id__in=wanted, state=Answer.ACCEPTED)
        joined = dict(rows.values("recruit_id").annotate(n=Count("pk")).values_list("recruit_id", "n"))
    return [_present(p, bundle, votes.get(p.id), asked.get(p.id), joined.get(p.id, 0)) for p in posts]


def _present(p: Post, bundle: Bundle, vote, asked, joined: int) -> dict:
    out = {
        "id": str(p.id),
        "author_id": bundle.user(p.author_id),
        "kind": p.kind,
        "text": p.text,
        "at": p.created_at,
        "edited": p.edited_at is not None,
        "media": bundle.file(p.media),
        "art": p.art,
        "likes": p.n_likes,
        "comments": p.n_comments,
        "shares": p.n_shares,
        "liked": p.liked,
        "saved": p.saved,
    }
    if p.kind == PostKind.POLL:
        out["poll"] = {
            "ends_at": p.poll_ends_at,
            "open": p.poll_ends_at is not None and p.poll_ends_at > timezone.now(),
            "voted": str(vote) if vote else None,
            "options": [{"id": str(o.id), "text": o.text, "votes": o.n} for o in p.options.all()],
        }
    recruit = getattr(p, "recruit", None)
    if recruit:
        out["recruit"] = {
            "position": recruit.position,
            "spots": recruit.spots,
            "joined": joined,
            "at": recruit.at,
            "venue_id": bundle.venue(recruit.venue_id),
            "price": recruit.price,
            "asked": asked or "none",
        }
    result = getattr(p, "result", None)
    if result:
        out["result"] = {
            "team_a": result.team_a,
            "team_b": result.team_b,
            "score_a": result.score_a,
            "score_b": result.score_b,
            "mvp_id": bundle.user(result.mvp_id),
            "venue_id": bundle.venue(result.venue_id),
        }
    return out


def tags(*, since=None, holding: str = "", most: int = 40) -> list[dict]:
    """The hashtags used most in public posts, with how often."""
    rows = PostTag.objects.filter(
        post__removed_at=None, post__author__is_active=True, post__author__private_account=False
    )
    if since:
        rows = rows.filter(created_at__gt=since)
    if holding:
        rows = rows.filter(key__contains=holding)
    top = list(rows.values("key").annotate(n=Count("id")).order_by("-n", "key")[:most])
    # Several spellings share a key; the last one written is shown.
    written = PostTag.objects.filter(key__in=[t["key"] for t in top]).order_by("id")
    spelled = dict(written.values_list("key", "tag"))
    return [{"tag": f"#{spelled[t['key']]}", "posts": t["n"]} for t in top]
