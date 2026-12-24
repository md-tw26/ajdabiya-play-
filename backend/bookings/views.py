from datetime import date, datetime, timedelta

from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from bookings import hours, service
from bookings.models import Booking, BookingState, PayMethod
from bookings.present import present_booking
from core.bundle import Bundle
from core.errors import not_found
from core.forms import query, read
from core.throttles import UserBurst, WriteRate
from venues.models import Venue, VenueState


class DaysIn(serializers.Serializer):
    day = serializers.DateField(required=False)
    days = serializers.IntegerField(min_value=1, max_value=15, default=1)
    venue = serializers.UUIDField(required=False)


def _instant(day: date) -> datetime:
    return datetime.combine(day, datetime.min.time(), hours.LOCAL)


@extend_schema(parameters=[DaysIn])
@api_view(["GET"])
@permission_classes([AllowAny])
def availability(request):
    """What is taken, for one pitch or for all of them.

    From `day` (today if missing) for `days` days, including the hours after
    midnight that belong to the last evening."""
    ask = query(request, DaysIn)
    first = ask.get("day") or hours.today()
    venues = Venue.objects.filter(state=VenueState.ACTIVE)
    if ask.get("venue"):
        venues = venues.filter(id=ask["venue"])
    start = _instant(first)
    end = _instant(first + timedelta(days=ask["days"])) + timedelta(hours=6)
    viewer = request.user if request.user.is_authenticated else None
    return Response(
        {
            "from": first,
            "days": ask["days"],
            "now": timezone.now(),
            "busy": service.busy(venues, start, end, viewer),
        }
    )


class HoldIn(serializers.Serializer):
    venue_id = serializers.UUIDField()
    start = serializers.DateTimeField()
    minutes = serializers.ChoiceField(hours.LENGTHS)


def _answer(request, booking: Booking, status: int = 200):
    bundle = Bundle(request)
    return bundle.answer(status, booking=present_booking(booking, bundle))


@extend_schema(methods=["POST"], request=HoldIn)
@api_view(["POST", "DELETE"])
@throttle_classes([UserBurst, WriteRate])
def hold(request):
    """Keeps an hour for five minutes while I pay (POST), or lets it go (DELETE)."""
    if request.method == "DELETE":
        service.release(request.user)
        return Response(status=204)
    form = read(request, HoldIn)
    venue = Venue.objects.filter(id=form["venue_id"]).first()
    if venue is None:
        raise not_found("pitch")
    return _answer(request, service.hold(request.user, venue, form["start"], form["minutes"]), 201)


class ConfirmIn(serializers.Serializer):
    method = serializers.ChoiceField([PayMethod.WALLET, PayMethod.CASH])


@extend_schema(request=ConfirmIn)
@api_view(["POST"])
@throttle_classes([UserBurst, WriteRate])
def confirm(request, booking_id):
    """Turns my hold into a booking, paid from the wallet or in cash there."""
    return _answer(request, service.confirm(request.user, booking_id, read(request, ConfirmIn)["method"]))


@api_view(["GET"])
def mine(request):
    """My bookings: coming and past, newest first. Holds are not listed."""
    rows = (
        Booking.objects.filter(user=request.user)
        .exclude(state__in=[BookingState.HELD, BookingState.EXPIRED])
        .select_related("match")
        .order_by("-period")[:200]
    )
    bundle = Bundle(request)
    return bundle.answer(bookings=[present_booking(b, bundle) for b in rows])


@api_view(["GET"])
def one(request, booking_id):
    """One booking of mine."""
    row = Booking.objects.filter(id=booking_id, user=request.user).select_related("match").first()
    if row is None:
        raise not_found("booking")
    return _answer(request, row)


@api_view(["POST"])
def cancel(request, booking_id):
    """Cancels a booking of mine.

    All the money comes back until six hours before kick-off, half after that."""
    return _answer(request, service.cancel(request.user, booking_id))
