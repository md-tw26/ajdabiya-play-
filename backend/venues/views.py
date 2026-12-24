"""What everyone sees of a pitch, and (under /manage/) how it is run."""

from datetime import datetime, timedelta

from django.db.models import Count, Q, Sum
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny, IsAuthenticatedOrReadOnly
from rest_framework.response import Response

from accounts.models import User
from bookings import hours
from bookings import service as bookings
from bookings.models import Booking, BookingState
from bookings.present import present_for_staff
from core.bundle import Bundle
from core.errors import not_found
from core.forms import read
from core.throttles import UserBurst, WriteRate
from venues import service
from venues.models import Facility, Surface, Venue, VenueType
from venues.present import bookable, present_venue, venue_rows


def _viewer(request) -> User | None:
    return request.user if request.user.is_authenticated else None


def _find(request, venue_id) -> Venue:
    row = bookable(_viewer(request)).filter(id=venue_id).first()
    if row is None:
        raise not_found("pitch")
    return row


@api_view(["GET"])
@permission_classes([AllowAny])
def venues(request):
    """Every pitch that takes bookings, optionally of one `city`."""
    rows = bookable(_viewer(request))
    if city := request.query_params.get("city"):
        rows = rows.filter(city_id=city)
    bundle = Bundle(request)
    return bundle.answer(venues=[present_venue(v, bundle) for v in rows])


@api_view(["GET"])
@permission_classes([AllowAny])
def venue(request, venue_id):
    """One pitch."""
    bundle = Bundle(request)
    return bundle.answer(venue=present_venue(_find(request, venue_id), bundle))


@api_view(["PUT", "DELETE"])
def favorite(request, venue_id):
    """Marks a pitch as a favourite, or takes the mark off."""
    service.favorite(_find(request, venue_id), request.user, request.method == "PUT")
    return Response(status=204)


class ReviewIn(serializers.Serializer):
    stars = serializers.IntegerField(min_value=1, max_value=5)
    text = serializers.CharField(max_length=500, allow_blank=True, default="")


@extend_schema(methods=["POST"], request=ReviewIn)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticatedOrReadOnly])
@throttle_classes([UserBurst, WriteRate])
def reviews(request, venue_id):
    """The reviews of a pitch, or mine after I played there."""
    found = _find(request, venue_id)
    if request.method == "POST":
        form = read(request, ReviewIn)
        service.review(found, request.user, form["stars"], form["text"])
        found = _find(request, venue_id)
    bundle = Bundle(request)
    viewer = _viewer(request)
    return bundle.answer(
        venue=present_venue(found, bundle),
        can_review=viewer is not None and service.can_review(found, viewer),
        reviews=[
            {
                "id": str(r.id),
                "user_id": bundle.user(r.user_id),
                "stars": r.stars,
                "text": r.text,
                "at": r.created_at,
            }
            for r in found.reviews.all()[:100]
        ],
    )


# --------------------------------------------------------------- running ----


class VenueIn(serializers.Serializer):
    name_ar = serializers.CharField(min_length=3, max_length=60)
    name_en = serializers.CharField(max_length=60, allow_blank=True, required=False)
    city_id = serializers.SlugField()
    district_id = serializers.SlugField(required=False, allow_null=True)
    kind = serializers.ChoiceField(VenueType)
    surface = serializers.ChoiceField(Surface)
    price_per_hour = serializers.IntegerField(min_value=1, max_value=5000)
    facilities = serializers.ListField(child=serializers.ChoiceField(Facility), required=False)
    open_hour = serializers.IntegerField(min_value=0, max_value=23)
    close_hour = serializers.IntegerField(min_value=1, max_value=30)
    phone = serializers.CharField(max_length=20, allow_blank=True, required=False)
    about_ar = serializers.CharField(max_length=600, allow_blank=True, required=False)
    about_en = serializers.CharField(max_length=600, allow_blank=True, required=False)
    latitude = serializers.FloatField(min_value=-90, max_value=90, required=False, allow_null=True)
    longitude = serializers.FloatField(min_value=-180, max_value=180, required=False, allow_null=True)
    photo_ids = serializers.ListField(child=serializers.UUIDField(), max_length=8, required=False)
    paused = serializers.BooleanField(required=False)


@extend_schema(methods=["POST"], request=VenueIn)
@api_view(["GET", "POST"])
def my_venues(request):
    """The pitches I own or work at, or a new one (it waits for approval)."""
    if request.method == "POST":
        made = service.save(request.user, read(request, VenueIn))
        ids = [made.id]
    else:
        ids = service.run_by(request.user).values_list("id", flat=True)
    bundle = Bundle(request)
    rows = venue_rows(request.user).filter(id__in=ids).prefetch_related("staff")
    return bundle.answer(
        201 if request.method == "POST" else 200,
        venues=[
            {
                **present_venue(v, bundle),
                "mine": v.owner_id == request.user.id,
                "staff": [bundle.user(s.user_id) for s in v.staff.all()],
            }
            for v in rows
        ],
    )


@extend_schema(request=VenueIn)
@api_view(["PATCH"])
def change_venue(request, venue_id):
    """Changes a pitch of mine: price, hours, photos, or pausing it."""
    found = service.find_run_by(request.user, venue_id)
    service.save(request.user, read(request, VenueIn, partial=True), found)
    bundle = Bundle(request)
    return bundle.answer(venue=present_venue(venue_rows(request.user).get(id=venue_id), bundle))


class StaffIn(serializers.Serializer):
    username = serializers.CharField(max_length=21)


@extend_schema(request=StaffIn)
@api_view(["POST"])
def staff(request, venue_id):
    """Adds someone to the pitch's staff by username."""
    found = service.find_run_by(request.user, venue_id)
    row = service.add_staff(request.user, found, read(request, StaffIn)["username"])
    bundle = Bundle(request)
    return bundle.answer(201, user_id=bundle.user(row.user_id))


@api_view(["DELETE"])
def one_staff(request, venue_id, user_id):
    """Takes someone off the pitch's staff."""
    service.remove_staff(request.user, service.find_run_by(request.user, venue_id), user_id)
    return Response(status=204)


@api_view(["GET"])
def day(request, venue_id, day):
    """One day of a pitch I run: every booking, closed hour and who comes."""
    found = service.find_run_by(request.user, venue_id)
    try:
        date = datetime.strptime(day, "%Y-%m-%d").date()
    except ValueError as bad:
        raise not_found("day") from bad
    rows = (
        Booking.objects.filter(
            venue=found,
            period__startswith__gte=hours.opens(found, date) - timedelta(hours=1),
            period__startswith__lt=hours.closes(found, date),
        )
        .exclude(state__in=[BookingState.EXPIRED, BookingState.HELD])
        .exclude(state=BookingState.CANCELLED, user=None)
        .select_related("user", "match")
        .order_by("period")
    )
    bundle = Bundle(request)
    return bundle.answer(bookings=[present_for_staff(b, bundle) for b in rows])


class CloseIn(serializers.Serializer):
    start = serializers.DateTimeField()
    minutes = serializers.IntegerField(min_value=30, max_value=60 * 24)
    note = serializers.CharField(max_length=140, allow_blank=True, default="")
    guest_name = serializers.CharField(max_length=60, allow_blank=True, default="")
    guest_phone = serializers.CharField(max_length=20, allow_blank=True, default="")
    total = serializers.IntegerField(min_value=0, max_value=100000, default=0)


@extend_schema(request=CloseIn)
@api_view(["POST"])
def close_time(request, venue_id):
    """Writes in an hour from the pitch's side: a phone booking or a closure."""
    found = service.find_run_by(request.user, venue_id)
    form = read(request, CloseIn)
    made = bookings.close_time(request.user, found, form.pop("start"), form.pop("minutes"), form)
    bundle = Bundle(request)
    return bundle.answer(201, booking=present_for_staff(made, bundle))


@api_view(["POST"])
def booking_action(request, booking_id, action):
    """Cash received (`paid`), nobody came (`no_show`), `cancel` with a full
    refund, or `open` an hour the pitch had closed."""
    row = bookings.staff_action(request.user, booking_id, action)
    bundle = Bundle(request)
    return bundle.answer(booking=present_for_staff(row, bundle))


@api_view(["GET"])
def summary(request, venue_id):
    """The last 30 days of a pitch I run, and what is coming."""
    found = service.find_run_by(request.user, venue_id)
    today = datetime.combine(hours.today(), datetime.min.time(), hours.LOCAL)
    taken = Q(state__in=[BookingState.CONFIRMED, BookingState.BLOCKED, BookingState.NO_SHOW])
    month = found.bookings.filter(
        taken,
        period__startswith__gte=today - timedelta(days=30),
        period__startswith__lt=today + timedelta(days=1),
    )
    paid = month.filter(paid_at__isnull=False)
    figures = paid.aggregate(
        online=Sum("total", filter=Q(method__in=["wallet", "card"])),
        cash=Sum("total", filter=~Q(method__in=["wallet", "card"])),
    )
    ahead = found.bookings.filter(
        state=BookingState.CONFIRMED, period__startswith__gte=today + timedelta(days=1)
    )
    return Response(
        {
            "bookings": month.filter(user__isnull=False).count(),
            "no_shows": month.filter(state=BookingState.NO_SHOW).count(),
            "online": figures["online"] or 0,
            "cash": figures["cash"] or 0,
            "ahead": ahead.aggregate(n=Count("id"), money=Sum("total")),
        }
    )
