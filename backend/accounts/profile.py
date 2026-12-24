"""Changing one's own account, and closing it."""

from django.db import IntegrityError, transaction
from django.utils import timezone

from accounts import tokens
from accounts.models import AuthSession, Block, Follow, User
from core.errors import ApiError
from core.models import City, District
from notifications.models import Notification
from uploads import service as uploads
from uploads.models import UploadKind

RESERVED = {"admin", "support", "ajdabiyaplay", "ajdabiya", "official", "system", "moderator", "help"}


def username_free(username: str, except_user: User | None = None) -> bool:
    if username.lower() in RESERVED:
        return False
    taken = User.objects.filter(username__iexact=username)
    return not (taken.exclude(pk=except_user.pk) if except_user else taken).exists()


def _made_up_username() -> str:
    import secrets

    while True:
        handle = f"player{secrets.randbelow(900_000) + 100_000}"
        if username_free(handle):
            return handle


@transaction.atomic
def update(user: User, change: dict) -> User:
    """Applies the fields that were sent. `change` was checked by the form."""
    if "city_id" in change:
        city = City.objects.filter(slug=change.pop("city_id"), active=True).first()
        if city is None:
            raise ApiError("invalid", "Unknown city.")
        user.city, user.district = city, None
    if "district_id" in change:
        slug = change.pop("district_id")
        user.district = District.objects.filter(city=user.city, slug=slug).first() if slug else None
    if "avatar_id" in change:
        user.avatar = uploads.mine(user, change.pop("avatar_id"), UploadKind.IMAGE)
    username = change.get("username")
    if username and not username_free(username, user):
        raise ApiError("username_taken", "This username is taken.", 409)
    finish = change.pop("finish_profile", False)
    was_private = user.private_account
    for name, value in change.items():
        setattr(user, name, value)
    if finish:
        user.profile_done = True
        user.username = user.username or _made_up_username()
    try:
        with transaction.atomic():
            user.save()
    except IntegrityError as race:  # someone took the name a moment ago
        raise ApiError("username_taken", "This username is taken.", 409) from race
    if was_private and not user.private_account:
        from accounts.social_graph import open_account

        open_account(user)
    return user


@transaction.atomic
def close_account(user: User, password: str) -> None:
    """Removes the person and keeps the facts others rely on: a match they
    played still happened, but the name, number, photos and posts are gone."""
    from bookings.models import Booking, BookingState
    from teams import service as teams

    if not user.check_password(password):
        raise ApiError("wrong_password", "The password is wrong.")
    wallet = getattr(user, "wallet", None)
    if wallet and wallet.balance > 0:
        raise ApiError(
            "wallet_not_empty", "Use or withdraw the wallet balance first.", 409, balance=wallet.balance
        )
    ahead = Booking.objects.filter(
        user=user, state=BookingState.CONFIRMED, period__startswith__gt=timezone.now()
    )
    if ahead.exists():
        raise ApiError("bookings_ahead", "Cancel your coming bookings first.", 409)
    if user.venues.exclude(state="paused").exists():
        raise ApiError("owns_venues", "Pause your pitches first.", 409)
    membership = getattr(user, "membership", None)
    if membership:
        teams.leave(membership.team, user)
    tokens.end_sessions(AuthSession.objects.filter(user=user))
    Follow.objects.filter(follower=user).delete()
    Follow.objects.filter(followed=user).delete()
    Block.objects.filter(blocker=user).delete()
    Notification.objects.filter(user=user).delete()
    user.posts.all().delete()
    user.stories.all().delete()
    for upload in user.uploads.all():
        upload.file.delete(save=False)
        upload.thumb.delete(save=False)
        upload.delete()
    user.name, user.name_en = "حساب محذوف", "Deleted account"
    user.phone = user.email = user.username = None
    user.bio, user.avatar, user.district = "", None, None
    user.verified = user.looking_for_team = user.is_active = False
    user.deleted_at = timezone.now()
    user.set_unusable_password()
    user.save()
