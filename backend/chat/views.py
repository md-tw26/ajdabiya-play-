import uuid

from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, throttle_classes
from rest_framework.response import Response

from accounts.models import User
from chat import people, service
from chat.models import Message, MessageKind, Participant
from chat.present import inbox_rows, present_message, present_thread
from core.bundle import Bundle
from core.errors import ApiError, not_found
from core.forms import read
from core.throttles import UserBurst, WriteRate
from uploads.models import Upload, UploadKind

PAGE = 40


@api_view(["GET"])
def threads(request):
    """My conversations, newest first.

    Conversations without a message yet are left out."""
    service.mark_delivered(request.user)
    bundle = Bundle(request)
    rows = (
        inbox_rows(request.user).filter(thread__last_message__isnull=False).order_by("-thread__last_message")
    )
    out = [present_thread(r, bundle) for r in rows[:200]]
    return bundle.answer(threads=[t for t in out if t["last"]])


def _one(request, row_filter):
    row = inbox_rows(request.user).filter(**row_filter).first()
    if row is None:
        raise not_found("conversation")
    return row


class ThreadPatch(serializers.Serializer):
    pinned = serializers.BooleanField(required=False)
    muted = serializers.BooleanField(required=False)
    marked_unread = serializers.BooleanField(required=False)
    request = serializers.BooleanField(required=False)


@extend_schema(methods=["PATCH"], request=ThreadPatch)
@api_view(["GET", "PATCH", "DELETE"])
def thread(request, thread_id):
    """One conversation: look at it, pin, mute or mark it, or clear it.

    Clearing hides what was said so far from me only."""
    row = _one(request, {"thread_id": thread_id})
    if request.method == "DELETE":
        service.clear(row)
        return Response(status=204)
    if request.method == "PATCH":
        change = read(request, ThreadPatch)
        if change:
            Participant.objects.filter(pk=row.pk).update(**change)
        row = _one(request, {"thread_id": thread_id})
    bundle = Bundle(request)
    return bundle.answer(thread=present_thread(row, bundle))


class DirectIn(serializers.Serializer):
    user_id = serializers.UUIDField()


@extend_schema(request=DirectIn)
@api_view(["POST"])
def open_direct(request):
    """The private conversation with someone, started if there is none."""
    other = User.objects.filter(id=read(request, DirectIn)["user_id"], is_active=True).first()
    if other is None or other.id == request.user.id:
        raise not_found("person")
    row = _one(request, {"thread": people.direct_thread(request.user, other)})
    bundle = Bundle(request)
    return bundle.answer(thread=present_thread(row, bundle))


@api_view(["POST"])
def open_support(request):
    """My conversation with the AjdabiyaPlay team."""
    row = _one(request, {"thread": service.support_thread(request.user)})
    bundle = Bundle(request)
    return bundle.answer(thread=present_thread(row, bundle))


class MessageIn(serializers.Serializer):
    client_id = serializers.CharField(max_length=40, required=False, default="")
    kind = serializers.ChoiceField(
        [k for k in MessageKind.values if k != MessageKind.SYSTEM], default=MessageKind.TEXT
    )
    text = serializers.CharField(max_length=2000, allow_blank=True, default="")
    reply_to = serializers.UUIDField(required=False, allow_null=True, default=None)
    ref = serializers.CharField(max_length=40, allow_blank=True, default="")
    media_id = serializers.UUIDField(required=False, allow_null=True, default=None)


@extend_schema(methods=["POST"], request=MessageIn)
@api_view(["GET", "POST"])
@throttle_classes([UserBurst, WriteRate])
def messages(request, thread_id):
    """The messages of a conversation, newest first, or a new one.

    `before` (a message id) asks for older ones."""
    row = service.membership(thread_id, request.user)
    bundle = Bundle(request)
    if request.method == "POST":
        form = read(request, MessageIn)
        media = None
        if form["media_id"]:
            media = Upload.objects.filter(
                id=form["media_id"], owner=request.user, kind=UploadKind.IMAGE
            ).first()
        sent = service.send(
            row.thread,
            request.user,
            text=form["text"],
            kind=form["kind"],
            client_id=form["client_id"],
            reply_to=form["reply_to"],
            ref=form["ref"],
            media=media,
        )
        return bundle.answer(201, message=present_message(sent, bundle))
    rows = row.thread.messages.select_related("media").prefetch_related("reactions")
    if row.cleared_to:
        rows = rows.filter(id__gt=row.cleared_to)
    before = request.query_params.get("before")
    if before:
        try:
            rows = rows.filter(id__lt=uuid.UUID(before))
        except ValueError as bad:
            raise ApiError("invalid", "`before` is not a message id.") from bad
    found = list(rows.order_by("-id")[: PAGE + 1])
    return bundle.answer(messages=[present_message(m, bundle) for m in found[:PAGE]], more=len(found) > PAGE)


@api_view(["POST"])
def read_thread(request, thread_id):
    """Marks everything in a conversation as read."""
    service.read(service.membership(thread_id, request.user))
    return Response(status=204)


def _my_message(request, message_id) -> Message:
    message = Message.objects.select_related("thread", "media").filter(id=message_id).first()
    if message is None:
        raise not_found("message")
    row = service.membership(message.thread_id, request.user)
    if row.cleared_to and message.id <= row.cleared_to:
        raise not_found("message")
    return message


@api_view(["GET", "DELETE"])
def message(request, message_id):
    """One message; its sender can delete it for everyone."""
    found = _my_message(request, message_id)
    if request.method == "DELETE":
        service.delete_message(found, request.user)
    bundle = Bundle(request)
    return bundle.answer(message=present_message(found, bundle))


class ReactionIn(serializers.Serializer):
    emoji = serializers.CharField(max_length=16)


@extend_schema(request=ReactionIn)
@api_view(["POST"])
def react(request, message_id):
    """Puts a reaction on a message, or takes the same one off."""
    found = _my_message(request, message_id)
    if found.deleted_at or found.sender_id is None:
        raise not_found("message")
    service.react(found, request.user, read(request, ReactionIn)["emoji"])
    bundle = Bundle(request)
    return bundle.answer(message=present_message(_my_message(request, message_id), bundle))
