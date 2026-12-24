"""The rules of conversations: who may write to whom, sending, reading,
reacting and deleting."""

from datetime import timedelta

from django.db import transaction
from django.utils import timezone

from accounts.models import MessagePolicy, User
from chat import people
from chat.models import Message, MessageKind, Participant, Reaction, Thread, ThreadKind
from core.bundle import bi
from core.errors import ApiError, forbidden, not_found
from core.ids import uuid7
from notifications import push
from realtime import live, presence


def membership(thread_id, user: User) -> Participant:
    row = (
        Participant.objects.select_related("thread")
        .filter(thread_id=thread_id, user=user, left_at=None)
        .first()
    )
    if row is None:
        raise not_found("conversation")
    return row


# --------------------------------------------------------------- sending ----


def _check_door(thread: Thread, sender: User) -> None:
    """Private chats only: blocked people cannot write, and each person decides
    who may start a conversation with them. The first message from someone they
    do not follow arrives as a request."""
    other = thread.people.select_related("user").exclude(user=sender).first()
    if other is None or not other.user.is_active:
        raise ApiError("person_gone", "This account no longer exists.", 410)
    if people.blocked_either_way(sender.id, other.user_id):
        raise ApiError("blocked", "You cannot message this person.", 403)
    talking = thread.last_message_id is not None and not other.request
    if talking:
        return
    knows = people.follows(other.user_id, sender.id)
    policy = other.user.message_policy
    if policy == MessagePolicy.NOBODY or (policy == MessagePolicy.FOLLOWERS and not knows):
        raise ApiError("messages_closed", "This person does not take new messages.", 403)
    if thread.last_message_id is None and not knows:
        Participant.objects.filter(pk=other.pk).update(request=True)


def send(
    thread: Thread,
    sender: User,
    *,
    text: str = "",
    kind: str = MessageKind.TEXT,
    client_id: str = "",
    reply_to=None,
    ref: str = "",
    media=None,
) -> Message:
    text = text.strip()
    if client_id:
        already = Message.objects.filter(sender=sender, client_id=client_id).first()
        if already:
            return already
    if kind == MessageKind.TEXT and not text:
        raise ApiError("empty_message", "Write something first.")
    if kind == MessageKind.IMAGE and media is None:
        raise ApiError("empty_message", "The picture is missing.")
    with transaction.atomic():
        thread = Thread.objects.select_for_update().get(pk=thread.pk)
        membership(thread.id, sender)
        if thread.kind == ThreadKind.DIRECT:
            _check_door(thread, sender)
        if reply_to and not Message.objects.filter(pk=reply_to, thread=thread).exists():
            reply_to = None
        message = Message.objects.create(
            id=uuid7(),
            thread=thread,
            sender=sender,
            kind=kind,
            text=text,
            client_id=client_id,
            reply_to_id=reply_to,
            ref=ref,
            media=media,
        )
        _arrive(thread, message)
        Participant.objects.filter(thread=thread, user=sender).update(
            read_to=message.id, delivered_to=message.id, request=False, marked_unread=False
        )
    if thread.kind == ThreadKind.SYSTEM and sender.id != support_user().id:
        _thank(thread)
    return message


def system_line(thread: Thread, ar: str, en: str) -> Message:
    """ "You joined the match": a line nobody wrote."""
    message = Message.objects.create(thread=thread, kind=MessageKind.SYSTEM, text=ar, text_en=en)
    _arrive(thread, message)
    return message


def _arrive(thread: Thread, message: Message) -> None:
    Thread.objects.filter(pk=thread.pk).update(last_message=message)
    others = [
        p
        for p in thread.people.filter(left_at=None).values("user_id", "muted", "request")
        if p["user_id"] != message.sender_id
    ]
    online = presence.online_among(p["user_id"] for p in others)
    here = [p["user_id"] for p in others if str(p["user_id"]) in online]
    Participant.objects.filter(thread=thread, user_id__in=here).update(delivered_to=message.id)
    everyone = [p["user_id"] for p in others] + ([message.sender_id] if message.sender_id else [])
    live.to_users(
        everyone,
        {
            "type": "message",
            "thread_id": str(thread.id),
            "message_id": str(message.id),
            "delivered_to": [str(i) for i in here],
        },
    )
    if message.kind != MessageKind.SYSTEM and push.enabled():
        away = [p["user_id"] for p in others if p["user_id"] not in here and not p["muted"]]
        transaction.on_commit(lambda: _alert(away, thread, message))


def _alert(user_ids, thread: Thread, message: Message) -> None:
    for user in User.objects.filter(id__in=user_ids):
        arabic = user.language != "en"
        name = message.sender.name if arabic else (message.sender.name_en or message.sender.name)
        body = message.text or ("أرسل لك رسالة" if arabic else "sent you a message")
        push.send(user, f"{name}: {body[:120]}", {"ref_type": "thread", "ref": thread.id})


# --------------------------------------------------------------- reading ----


def read(row: Participant) -> None:
    last = row.thread.messages.order_by("-id").values_list("id", flat=True).first()
    if last is None:
        return
    fresh = row.read_to is None or row.read_to < last
    Participant.objects.filter(pk=row.pk).update(read_to=last, delivered_to=last, marked_unread=False)
    if fresh:
        everyone = row.thread.people.filter(left_at=None).values_list("user_id", flat=True)
        live.to_users(
            everyone,
            {
                "type": "receipt",
                "thread_id": str(row.thread_id),
                "user_id": str(row.user_id),
                "read_to": str(last),
                "delivered_to": str(last),
            },
        )


def mark_delivered(user: User) -> None:
    """The app just asked for its inbox, so everything waiting has arrived."""
    rows = Participant.objects.filter(user=user, left_at=None, thread__last_message__isnull=False)
    for row in rows.select_related("thread"):
        last = row.thread.last_message_id
        if row.delivered_to is None or row.delivered_to < last:
            Participant.objects.filter(pk=row.pk).update(delivered_to=last)
            others = row.thread.people.filter(left_at=None).exclude(user=user)
            live.to_users(
                others.values_list("user_id", flat=True),
                {
                    "type": "receipt",
                    "thread_id": str(row.thread_id),
                    "user_id": str(user.id),
                    "read_to": str(row.read_to) if row.read_to else None,
                    "delivered_to": str(last),
                },
            )


# --------------------------------------------------- changing a message ----


def _tell_changed(message: Message) -> None:
    ids = message.thread.people.filter(left_at=None).values_list("user_id", flat=True)
    event = {"type": "message_changed", "thread_id": str(message.thread_id), "message_id": str(message.id)}
    live.to_users(ids, event)


def react(message: Message, user: User, emoji: str) -> None:
    """Puts a reaction on, or takes the same one off."""
    row, made = Reaction.objects.get_or_create(message=message, user=user, emoji=emoji)
    if not made:
        row.delete()
    _tell_changed(message)


def delete_message(message: Message, user: User) -> None:
    if message.sender_id != user.id:
        raise forbidden("Only the sender can delete a message.")
    if message.deleted_at is None:
        message.deleted_at = timezone.now()
        message.text = ""
        message.media = None
        message.save(update_fields=["deleted_at", "text", "media"])
        message.reactions.all().delete()
        _tell_changed(message)


def clear(row: Participant) -> None:
    """ "Delete chat": hides what was said so far from this person only."""
    last = row.thread.last_message_id
    Participant.objects.filter(pk=row.pk).update(
        cleared_to=last, read_to=last, request=False, pinned=False, marked_unread=False
    )


# ---------------------------------------------------- groups and support ----


def group_thread(kind: ThreadKind, *, team=None, match=None, ar: str, en: str) -> Thread:
    link = {"team": team} if team else {"match": match}
    thread, _ = Thread.objects.get_or_create(**link, defaults={"kind": kind, "title_ar": ar, "title_en": en})
    return thread


def leave_group(thread: Thread | None, user_id) -> None:
    if thread:
        Participant.objects.filter(thread=thread, user_id=user_id).update(left_at=timezone.now())
        live.to_user(user_id, {"type": "changed", "topic": "threads"})


SUPPORT = "ajdabiyaplay"


def support_user() -> User:
    """The team's own account. It talks to new people and answers support."""
    user = User.objects.filter(username=SUPPORT).first()
    if user is None:
        user = User(
            username=SUPPORT,
            name="أجدابيا بلاي",
            name_en="AjdabiyaPlay",
            role="admin",
            bio="الحساب الرسمي لتطبيق أجدابيا بلاي ⚽",
            verified=True,
            profile_done=True,
        )
        user.set_unusable_password()
        user.save()
    return user


def support_thread(user: User) -> Thread:
    team = support_user()
    title = bi("فريق أجدابيا بلاي", "AjdabiyaPlay Team")
    thread, made = Thread.objects.get_or_create(
        pair=f"support:{user.id}",
        defaults={"kind": ThreadKind.SYSTEM, "title_ar": title["ar"], "title_en": title["en"]},
    )
    if made:
        people.add_people(thread, [user.id, team.id])
    return thread


def _thank(thread: Thread) -> None:
    """An automatic "we got it", at most once a day per conversation."""
    team = support_user()
    day_ago = timezone.now() - timedelta(days=1)
    if not Message.objects.filter(thread=thread, sender=team, created_at__gt=day_ago).exists():
        send(thread, team, text="وصلتنا رسالتك، وسيرد عليك أحد أعضاء الفريق هنا.")
