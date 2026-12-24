"""How a pitch looks to the app."""

import math

from django.db.models import Avg, Count, Exists, OuterRef, Prefetch, Q, Subquery, Value
from django.db.models.functions import Coalesce

from accounts.models import User
from core.bundle import Bundle, bi, place
from venues.models import Venue, VenueFavorite, VenuePhoto, VenueReview, VenueState


def venue_rows(viewer: User | None):
    """Pitches with their stars and whether the viewer marked them."""
    reviews = VenueReview.objects.filter(venue=OuterRef("pk")).order_by().values("venue")
    liked = Value(False)
    if viewer:
        liked = Exists(VenueFavorite.objects.filter(venue=OuterRef("pk"), user=viewer))
    return (
        Venue.objects.annotate(
            stars=Coalesce(Subquery(reviews.annotate(a=Avg("stars")).values("a")), 0.0),
            n_reviews=Coalesce(Subquery(reviews.annotate(n=Count("pk")).values("n")), 0),
            liked=liked,
        )
        .select_related("city", "district")
        .prefetch_related(Prefetch("photos", queryset=VenuePhoto.objects.select_related("upload")))
    )


def bookable(viewer: User | None):
    """What everyone sees, plus the viewer's own pitches in any state."""
    allowed = Q(state=VenueState.ACTIVE)
    if viewer:
        allowed |= Q(owner=viewer) | Q(staff__user=viewer)
    return venue_rows(viewer).filter(allowed).distinct()


def _km_from_centre(v: Venue) -> float:
    city = v.city
    if None in (v.latitude, v.longitude, city.latitude, city.longitude):
        return 0.0
    a, b = math.radians(city.latitude), math.radians(v.latitude)
    step = math.radians(v.longitude - city.longitude)
    inside = math.sin((b - a) / 2) ** 2 + math.cos(a) * math.cos(b) * math.sin(step / 2) ** 2
    return round(2 * 6371 * math.asin(math.sqrt(inside)), 1)


def present_venue(v: Venue, bundle: Bundle) -> dict:
    return {
        "id": str(v.id),
        "name": bi(v.name_ar, v.name_en),
        "city": place(v.city),
        "district": place(v.district),
        "type": v.kind,
        "surface": v.surface,
        "price_per_hour": v.price_per_hour,
        "rating": round(v.stars, 2),
        "reviews": v.n_reviews,
        "facilities": v.facilities,
        "open_hour": v.open_hour,
        "close_hour": v.close_hour,
        "distance_km": _km_from_centre(v),
        "latitude": v.latitude,
        "longitude": v.longitude,
        "owner_id": bundle.user(v.owner_id),
        "phone": v.phone,
        "about": bi(v.about_ar, v.about_en),
        "art": v.art,
        "photos": [bundle.file(p.upload) for p in v.photos.all()],
        "state": v.state,
        "favorite": v.liked,
    }
