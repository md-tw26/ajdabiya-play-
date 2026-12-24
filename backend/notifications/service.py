"""Telling people what happened: a row in their list, a live message to the
open app, and a push alert when the app is closed."""

from datetime import timedelta

from django.db import transaction
from django.utils import timezone

from accounts.models import Block, User
from notifications import push
from notifications.models import NoticeKind, Notification
from realtime import live

# Which switch in Settings controls the push alert of each kind.
_SWITCH = {
    NoticeKind.LIKE: "push_likes",
    NoticeKind.COMMENT: "push_comments",
    NoticeKind.MENTION: "push_comments",
    NoticeKind.FOLLOW: "push_likes",
    NoticeKind.CHALLENGE: "push_matches",
    NoticeKind.JOIN: "push_matches",
    NoticeKind.MATCH: "push_matches",
    NoticeKind.TOURNAMENT: "push_matches",
    NoticeKind.BOOKING: "push_bookings",
    NoticeKind.SYSTEM: "push_news",
}
# One of these per person and post is enough; more would be noise.
_ONCE = (NoticeKind.LIKE, NoticeKind.FOLLOW)


def notify(
    user_id,
    kind: NoticeKind,
    ar: str,
    en: str,
    *,
    actor=None,
    ref_type: str = "",
    ref="",
    actionable: bool = False,
) -> Notification | None:
    if user_id is None or (actor and actor.pk == user_id):
        return None
    if actor and Block.objects.filter(blocker_id=user_id, blocked=actor).exists():
        return None
    if kind in _ONCE:
        since = timezone.now() - timedelta(days=1)
        seen = Notification.objects.filter(
            user_id=user_id, kind=kind, actor=actor, ref=str(ref), created_at__gt=since
        )
        if seen.exists():
            return None
    notice = Notification.objects.create(
        user_id=user_id,
        kind=kind,
        actor=actor,
        text_ar=ar[:240],
        text_en=en[:240],
        ref_type=ref_type,
        ref=str(ref),
        actionable=actionable,
    )
    live.to_user(user_id, {"type": "changed", "topic": "notifications"})
    transaction.on_commit(lambda: _push(notice))
    return notice


def notify_many(user_ids, kind, ar, en, **about) -> None:
    for user_id in {i for i in user_ids if i}:
        notify(user_id, kind, ar, en, **about)


def _push(notice: Notification) -> None:
    if not push.enabled():
        return
    user = User.objects.filter(pk=notice.user_id).first()
    if not user or not getattr(user, _SWITCH[notice.kind], True):
        return
    arabic = user.language != "en"
    text = notice.text_ar if arabic else notice.text_en
    if notice.actor_id:
        name = notice.actor.name if arabic else (notice.actor.name_en or notice.actor.name)
        text = f"{name} {text}"
    push.send(user, text, {"kind": notice.kind, "ref_type": notice.ref_type, "ref": notice.ref})


def settle(ref_type: str, ref, *, accepted: bool, user_id=None) -> None:
    """Marks the accept / decline notice about something as answered."""
    waiting = Notification.objects.filter(
        ref_type=ref_type, ref=str(ref), actionable=True, accepted__isnull=True
    )
    if user_id:
        waiting = waiting.filter(user_id=user_id)
    people = list(waiting.values_list("user_id", flat=True))
    waiting.filter(read_at__isnull=True).update(read_at=timezone.now())
    waiting.update(accepted=accepted)
    live.to_users(people, {"type": "changed", "topic": "notifications"})
