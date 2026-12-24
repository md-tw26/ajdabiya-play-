"""Conversations as the app reads them."""

import uuid
from collections import defaultdict

from django.db.models import Count, OuterRef, Subquery, UUIDField, Value
from django.db.models.functions import Coalesce

from chat.models import Message, Participant, ThreadKind
from core.bundle import Bundle, bi

_NOTHING_READ = Value(uuid.UUID(int=0), output_field=UUIDField())


def inbox_rows(user):
    """This person's conversations, each with how many messages wait in it."""
    waiting = (
        Message.objects.filter(
            thread=OuterRef("thread"),
            id__gt=Coalesce(OuterRef("read_to"), _NOTHING_READ),
            sender__isnull=False,
            deleted_at=None,
        )
        .exclude(sender=user)
        .order_by()
        .values("thread")
        .annotate(n=Count("id"))
        .values("n")
    )
    return (
        Participant.objects.filter(user=user, left_at=None)
        .select_related("thread", "thread__last_message", "thread__last_message__media")
        .prefetch_related("thread__people", "thread__last_message__reactions")
        .annotate(waiting=Coalesce(Subquery(waiting), 0))
    )


def present_message(m: Message, bundle: Bundle) -> dict:
    reactions = defaultdict(list)
    for r in m.reactions.all():
        reactions[r.emoji].append(str(r.user_id))
    return {
        "id": str(m.id),
        "thread_id": str(m.thread_id),
        "sender_id": bundle.user(m.sender_id),
        "kind": m.kind,
        "text": m.text,
        "text_en": m.text_en,
        "at": m.created_at,
        "reply_to": str(m.reply_to_id) if m.reply_to_id else None,
        "ref": m.ref,
        "media": bundle.file(m.media),
        "client_id": m.client_id,
        "deleted": m.deleted_at is not None,
        "reactions": reactions,
    }


def present_thread(row: Participant, bundle: Bundle) -> dict:
    t = row.thread
    people = [p for p in t.people.all() if p.left_at is None or t.kind == ThreadKind.DIRECT]
    last = t.last_message
    if last and row.cleared_to and last.id <= row.cleared_to:
        last = None
    for p in people:
        bundle.user(p.user_id)
    return {
        "id": str(t.id),
        "kind": t.kind,
        "title": bi(t.title_ar, t.title_en) if t.title_ar else None,
        "ref": str(t.team_id or t.match_id or ""),
        "people": [
            {
                "user_id": str(p.user_id),
                "read_to": str(p.read_to) if p.read_to else None,
                "delivered_to": str(p.delivered_to) if p.delivered_to else None,
            }
            for p in people
        ],
        "last": present_message(last, bundle) if last else None,
        "unread": max(row.waiting, 1) if row.marked_unread else row.waiting,
        "muted": row.muted,
        "pinned": row.pinned,
        "request": row.request,
    }
