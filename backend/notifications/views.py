from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view
from rest_framework.response import Response

from core.bundle import Bundle, bi
from core.errors import not_found
from core.forms import read
from core.paging import page
from notifications.models import Notification
from realtime import live


def _present(n: Notification, bundle: Bundle) -> dict:
    return {
        "id": str(n.id),
        "kind": n.kind,
        "at": n.created_at,
        "text": bi(n.text_ar, n.text_en),
        "actor_id": bundle.user(n.actor_id),
        "ref_type": n.ref_type,
        "ref": n.ref,
        "read": n.read_at is not None,
        "actionable": n.actionable,
        "accepted": n.accepted,
    }


@api_view(["GET", "DELETE"])
def notifications(request):
    """What happened to me, newest first. DELETE clears the list."""
    mine = Notification.objects.filter(user=request.user)
    if request.method == "DELETE":
        mine.exclude(actionable=True, accepted=None).delete()
        return Response(status=204)
    rows, following = page(request, mine, size=40)
    bundle = Bundle(request)
    return bundle.answer(
        notifications=[_present(n, bundle) for n in rows],
        unread=mine.filter(read_at=None).count(),
        next=following,
    )


class ReadIn(serializers.Serializer):
    ids = serializers.ListField(child=serializers.UUIDField(), required=False, max_length=100)


@extend_schema(request=ReadIn)
@api_view(["POST"])
def mark_read(request):
    """Marks some of my notifications as read, or all of them without `ids`."""
    rows = Notification.objects.filter(user=request.user, read_at=None)
    if ids := read(request, ReadIn).get("ids"):
        rows = rows.filter(id__in=ids)
    rows.update(read_at=timezone.now())
    live.changed("notifications", users=[request.user.id])
    return Response(status=204)


@api_view(["DELETE"])
def one(request, notice_id):
    """Removes one notification from my list."""
    if not Notification.objects.filter(user=request.user, id=notice_id).delete()[0]:
        raise not_found("notification")
    return Response(status=204)
