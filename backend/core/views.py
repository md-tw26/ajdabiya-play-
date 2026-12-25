from django.conf import settings
from django.db import connection
from django.utils import timezone
from rest_framework.decorators import api_view, authentication_classes, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from core.bundle import bi
from core.models import City


@api_view(["GET"])
@permission_classes([AllowAny])
def setup(request):
    """What the app needs before anyone signs in: cities and the rules it shows."""
    from bookings import hours
    from bookings import service as bookings
    from wallet import payments

    cities = City.objects.filter(active=True).prefetch_related("districts")
    return Response(
        {
            "cities": [
                {
                    "id": c.slug,
                    **bi(c.name_ar, c.name_en),
                    "districts": [{"id": d.slug, **bi(d.name_ar, d.name_en)} for d in c.districts.all()],
                }
                for c in cities
            ],
            "booking": {
                "days_ahead": hours.DAYS_AHEAD,
                "lengths": hours.LENGTHS,
                "hold_seconds": int(bookings.HOLD_FOR.total_seconds()),
                "full_refund_hours": int(bookings.FULL_REFUND_BEFORE.total_seconds() // 3600),
            },
            "payments": {
                "cards": payments.provider().name != "none",
                "sandbox": payments.provider().name == "sandbox",
                "top_up_least": payments.TOP_UP_LEAST,
                "top_up_most": payments.TOP_UP_MOST,
            },
            # The app shows every time on Libya's clock, wherever the phone is.
            "utc_offset_minutes": int(timezone.localtime().utcoffset().total_seconds() // 60),
            "test_mode": settings.TRYING,
            "demo": _demo_accounts() if settings.TRYING else [],
        }
    )


def _demo_accounts() -> list[dict]:
    """While trying things out with the sample data, the sign-in screen offers
    one account of each kind. A live server never answers with this."""
    from accounts.models import User
    from core.demo.build import PASSWORD, SHOWCASE

    known = {u.username: u for u in User.objects.filter(username__in=SHOWCASE, is_active=True)}
    return [
        {
            "role": known[name].role,
            "name": known[name].name,
            "name_en": known[name].name_en,
            "identifier": name,
            "password": PASSWORD,
        }
        for name in SHOWCASE
        if name in known
    ]


@api_view(["GET"])
@authentication_classes([])
@permission_classes([AllowAny])
@throttle_classes([])
def health(request):
    """Says "ok" when the server and its database answer."""
    with connection.cursor() as cursor:
        cursor.execute("SELECT 1")
    return Response({"ok": True, "name": "AjdabiyaPlay"})
