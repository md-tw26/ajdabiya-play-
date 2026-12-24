from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, throttle_classes
from rest_framework.response import Response

from core.forms import read
from core.throttles import UserBurst, WriteRate
from support import service
from support.models import Ticket


class TicketIn(serializers.Serializer):
    subject = serializers.CharField(max_length=120)
    category = serializers.CharField(max_length=30)
    message = serializers.CharField(max_length=2000, allow_blank=True, default="")
    report = serializers.BooleanField(default=False)
    target_type = serializers.CharField(max_length=12, allow_blank=True, default="")
    target_id = serializers.CharField(max_length=40, allow_blank=True, default="")
    target_label = serializers.CharField(max_length=120, allow_blank=True, default="")


def _present(t: Ticket) -> dict:
    return {
        "id": str(t.id),
        "number": f"T-{t.number}",
        "subject": t.subject,
        "category": t.category,
        "message": t.message,
        "at": t.created_at,
        "state": t.state,
        "report": t.report,
        "target_label": t.target_label,
        "reply": t.reply,
    }


@extend_schema(methods=["POST"], request=TicketIn)
@api_view(["GET", "POST"])
@throttle_classes([UserBurst, WriteRate])
def tickets(request):
    """My questions and reports, or a new one."""
    if request.method == "POST":
        return Response({"ticket": _present(service.submit(request.user, read(request, TicketIn)))}, 201)
    return Response({"tickets": [_present(t) for t in request.user.tickets.all()[:100]]})
