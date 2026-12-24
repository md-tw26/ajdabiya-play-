"""Who is in which conversation."""

import uuid

from django.db.models import Q

from accounts.models import Block, Follow, FollowState, User
from chat.models import Participant, Thread, ThreadKind


def pair_key(a, b) -> str:
    return ":".join(sorted((str(a), str(b))))


def others_in(thread_id, user_id) -> list[str]:
    """Everyone else in the thread, or nobody if `user_id` is not in it."""
    try:
        thread_id = uuid.UUID(str(thread_id))
    except ValueError:
        return []
    ids = set(Participant.objects.filter(thread_id=thread_id, left_at=None).values_list("user_id", flat=True))
    return [str(i) for i in ids if str(i) != str(user_id)] if user_id in ids else []


def contacts_of(user_id) -> list[str]:
    """People to tell when this person comes online: those they talk to
    privately, unless they chose to hide it."""
    if not User.objects.filter(pk=user_id, show_online=True).exists():
        return []
    mine = Participant.objects.filter(user_id=user_id, thread__kind=ThreadKind.DIRECT).values("thread_id")
    others = Participant.objects.filter(thread_id__in=mine).exclude(user_id=user_id)
    return [str(i) for i in others.values_list("user_id", flat=True).distinct()[:300]]


def follows(a_id, b_id) -> bool:
    return Follow.objects.filter(follower_id=a_id, followed_id=b_id, state=FollowState.ACCEPTED).exists()


def blocked_either_way(a_id, b_id) -> bool:
    return Block.objects.filter(
        Q(blocker_id=a_id, blocked_id=b_id) | Q(blocker_id=b_id, blocked_id=a_id)
    ).exists()


def direct_thread(a: User, b: User) -> Thread:
    """The private thread of two people, made the first time it is needed."""
    thread, made = Thread.objects.get_or_create(
        pair=pair_key(a.id, b.id), defaults={"kind": ThreadKind.DIRECT}
    )
    if made:
        Participant.objects.bulk_create(
            [Participant(thread=thread, user=a), Participant(thread=thread, user=b)], ignore_conflicts=True
        )
    return thread


def add_people(thread: Thread, user_ids) -> None:
    ids = {i for i in user_ids if i}
    Participant.objects.filter(thread=thread, user_id__in=ids).update(left_at=None)
    Participant.objects.bulk_create(
        [Participant(thread=thread, user_id=i) for i in ids], ignore_conflicts=True
    )
