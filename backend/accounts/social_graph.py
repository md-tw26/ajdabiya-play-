"""Following, approving followers, and blocking."""

from django.db import transaction
from django.db.models import Q

from accounts.models import Block, Follow, FollowState, User
from chat.people import blocked_either_way
from core.errors import ApiError, not_found
from notifications.models import NoticeKind, Notification
from notifications.service import notify, settle
from realtime import live


@transaction.atomic
def follow(me: User, other: User) -> str:
    """Follows at once, or asks first when the account is private."""
    if me.id == other.id:
        raise ApiError("invalid", "You cannot follow yourself.")
    if blocked_either_way(me.id, other.id):
        raise ApiError("blocked", "You cannot follow this person.", 403)
    state = FollowState.PENDING if other.private_account else FollowState.ACCEPTED
    link, made = Follow.objects.get_or_create(follower=me, followed=other, defaults={"state": state})
    if made and link.state == FollowState.PENDING:
        notify(
            other.id,
            NoticeKind.FOLLOW,
            "يطلب متابعتك",
            "asked to follow you",
            actor=me,
            ref_type="followRequest",
            ref=link.id,
            actionable=True,
        )
    elif made:
        notify(
            other.id,
            NoticeKind.FOLLOW,
            "بدأ متابعتك",
            "started following you",
            actor=me,
            ref_type="user",
            ref=me.id,
        )
    return link.state


@transaction.atomic
def unfollow(me: User, other_id) -> None:
    link = Follow.objects.filter(follower=me, followed_id=other_id).first()
    if link:
        Notification.objects.filter(ref_type="followRequest", ref=str(link.id)).delete()
        link.delete()
        live.changed("notifications", users=[other_id])


@transaction.atomic
def answer_follow(me: User, link_id, *, accept: bool) -> None:
    link = Follow.objects.filter(id=link_id, followed=me, state=FollowState.PENDING).first()
    if link is None:
        raise not_found("request")
    settle("followRequest", link.id, accepted=accept, user_id=me.id)
    if not accept:
        link.delete()
        return
    link.state = FollowState.ACCEPTED
    link.save(update_fields=["state"])
    notify(
        link.follower_id,
        NoticeKind.FOLLOW,
        "وافق على متابعتك له",
        "accepted your follow request",
        actor=me,
        ref_type="user",
        ref=me.id,
    )


@transaction.atomic
def open_account(me: User) -> None:
    """Going public answers everyone who was waiting with a yes."""
    for link in Follow.objects.filter(followed=me, state=FollowState.PENDING):
        answer_follow(me, link.id, accept=True)


@transaction.atomic
def block(me: User, other: User) -> None:
    if me.id == other.id:
        raise ApiError("invalid", "You cannot block yourself.")
    Block.objects.get_or_create(blocker=me, blocked=other)
    Follow.objects.filter(Q(follower=me, followed=other) | Q(follower=other, followed=me)).delete()


def unblock(me: User, other_id) -> None:
    Block.objects.filter(blocker=me, blocked_id=other_id).delete()


def hidden_from(viewer: User | None) -> set:
    """People this viewer must not see and who must not see them."""
    if viewer is None:
        return set()
    pairs = Block.objects.filter(Q(blocker=viewer) | Q(blocked=viewer)).values_list(
        "blocker_id", "blocked_id"
    )
    return {b if a == viewer.id else a for a, b in pairs}


def may_see_posts_of(viewer: User | None, author: User) -> bool:
    if viewer and viewer.id == author.id:
        return True
    if viewer and author.id in hidden_from(viewer):
        return False
    if not author.private_account:
        return True
    return bool(
        viewer
        and Follow.objects.filter(follower=viewer, followed=author, state=FollowState.ACCEPTED).exists()
    )
