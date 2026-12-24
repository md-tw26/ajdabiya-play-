"""Rules around pitches: reviews, favourites, and running one."""

from django.db import transaction
from django.utils import timezone

from accounts.models import Role, User
from bookings.models import Booking, BookingState
from bookings.service import may_run
from core.errors import ApiError, conflict, forbidden, not_found
from core.models import City, District
from notifications.models import NoticeKind
from notifications.service import notify
from uploads import service as uploads
from uploads.models import UploadKind
from venues.models import Venue, VenueFavorite, VenuePhoto, VenueReview, VenueStaff, VenueState

MOST_PHOTOS = 8


def favorite(venue: Venue, user: User, on: bool) -> None:
    if on:
        VenueFavorite.objects.get_or_create(venue=venue, user=user)
    else:
        VenueFavorite.objects.filter(venue=venue, user=user).delete()


def can_review(venue: Venue, user: User) -> bool:
    """Only people who played there, once each."""
    if venue.reviews.filter(user=user).exists():
        return False
    return Booking.objects.filter(
        venue=venue, user=user, state=BookingState.CONFIRMED, period__endswith__lte=timezone.now()
    ).exists() or _played_there(venue, user)


def _played_there(venue: Venue, user: User) -> bool:
    from matches.models import MatchPlayer, MatchState

    return MatchPlayer.objects.filter(
        user=user, match__venue=venue, match__state=MatchState.FINISHED
    ).exists()


def review(venue: Venue, user: User, stars: int, text: str) -> VenueReview:
    if not can_review(venue, user):
        raise conflict("cannot_review", "You can review a pitch once, after playing there.")
    row = VenueReview.objects.create(venue=venue, user=user, stars=stars, text=text.strip())
    notify(
        venue.owner_id,
        NoticeKind.BOOKING,
        f"قيّم {venue.name_ar} بـ {stars} من 5",
        f"rated {venue.name_en or venue.name_ar} {stars} out of 5",
        actor=user,
        ref_type="venue",
        ref=venue.id,
    )
    return row


# ----------------------------------------------------------- running one ----

_PLAIN = (
    "name_ar",
    "name_en",
    "kind",
    "surface",
    "price_per_hour",
    "facilities",
    "open_hour",
    "close_hour",
    "phone",
    "about_ar",
    "about_en",
    "latitude",
    "longitude",
)


@transaction.atomic
def save(user: User, form: dict, venue: Venue | None = None) -> Venue:
    """Adds a pitch, or changes one. A new pitch waits for the team's approval
    before anyone can book it."""
    if venue is None:
        if user.role not in (Role.OWNER, Role.ADMIN):
            raise forbidden("Only a pitch owner's account can add a pitch.")
        venue = Venue(owner=user)
    elif venue.owner_id != user.id and not user.is_staff:
        raise forbidden("Only the owner can change the pitch.")
    for name in _PLAIN:
        if name in form:
            setattr(venue, name, form[name])
    if "city_id" in form:
        venue.city = City.objects.filter(slug=form["city_id"]).first() or venue.city
    if "district_id" in form:
        venue.district = District.objects.filter(city=venue.city, slug=form["district_id"]).first()
    if venue.close_hour <= venue.open_hour:
        raise ApiError("bad_hours", "The closing hour must be after the opening hour.")
    if "paused" in form and venue.state != VenueState.PENDING:
        venue.state = VenueState.PAUSED if form["paused"] else VenueState.ACTIVE
    venue.save()
    if "photo_ids" in form:
        _set_photos(venue, user, form["photo_ids"])
    return venue


def _set_photos(venue: Venue, user: User, ids: list) -> None:
    kept = {p.upload_id: p for p in venue.photos.all()}
    venue.photos.exclude(upload_id__in=ids).delete()
    for position, upload_id in enumerate(ids[:MOST_PHOTOS]):
        if upload_id in kept:
            VenuePhoto.objects.filter(pk=kept[upload_id].pk).update(position=position)
        else:
            upload = uploads.mine(user, upload_id, UploadKind.IMAGE)
            VenuePhoto.objects.create(venue=venue, upload=upload, position=position)


def add_staff(owner: User, venue: Venue, username: str) -> VenueStaff:
    if venue.owner_id != owner.id and not owner.is_staff:
        raise forbidden("Only the owner can add staff.")
    person = User.objects.filter(username__iexact=username.removeprefix("@"), is_active=True).first()
    if person is None or person.id == venue.owner_id:
        raise not_found("person")
    row, made = VenueStaff.objects.get_or_create(venue=venue, user=person)
    if made:
        if person.role == Role.PLAYER:
            User.objects.filter(pk=person.pk).update(role=Role.STAFF)
        notify(
            person.id,
            NoticeKind.BOOKING,
            f"أضافك إلى فريق عمل {venue.name_ar}",
            f"added you to the staff of {venue.name_en or venue.name_ar}",
            actor=owner,
            ref_type="venue",
            ref=venue.id,
        )
    return row


def remove_staff(owner: User, venue: Venue, user_id) -> None:
    if venue.owner_id != owner.id and not owner.is_staff:
        raise forbidden("Only the owner can remove staff.")
    VenueStaff.objects.filter(venue=venue, user_id=user_id).delete()
    if not VenueStaff.objects.filter(user_id=user_id).exists():
        User.objects.filter(pk=user_id, role=Role.STAFF).update(role=Role.PLAYER)


def run_by(user: User):
    """The pitches this person owns or works at."""
    from django.db.models import Q

    if user.is_staff:
        return Venue.objects.all()
    return Venue.objects.filter(Q(owner=user) | Q(staff__user=user)).distinct()


def find_run_by(user: User, venue_id) -> Venue:
    venue = Venue.objects.filter(id=venue_id).first()
    if venue is None or not may_run(user, venue):
        raise not_found("pitch")
    return venue
