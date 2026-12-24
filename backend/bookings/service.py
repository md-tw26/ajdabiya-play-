"""Booking a pitch: hold → pay → confirmed, and cancelling.

How a double booking is prevented, in three layers:

1. `hold` puts a row in the table before any money moves. PostgreSQL refuses
   the row if it overlaps another one on the same pitch (`booking_no_overlap`),
   so of two people pressing at once exactly one gets the hour.
2. The same row becomes the booking when it is paid for. The hour is never
   free in between.
3. A card payment that ends after the hold ran out takes the hour again, by
   the same rule; if someone else has it, the money goes to the wallet.
"""

import secrets
from datetime import datetime, timedelta

from django.db import IntegrityError, transaction
from django.db.models import Q
from django.utils import timezone

from accounts.models import User
from bookings import hours
from bookings.models import TAKES_THE_HOUR, Booking, BookingState, PayMethod
from core.errors import ApiError, conflict, forbidden, not_found
from core.text import spoken_time
from notifications.models import NoticeKind
from notifications.service import notify
from realtime import live
from venues.models import Venue, VenueState
from wallet import ledger
from wallet.models import EntryKind

HOLD_FOR = timedelta(minutes=5)
CARD_HOLD_FOR = timedelta(minutes=15)  # paying on a bank's page takes longer
FULL_REFUND_BEFORE = timedelta(hours=6)
MOST_CASH_BOOKINGS = 2  # unpaid bookings one person may have waiting
MOST_HOLDS = 2  # hours one person may keep while paying by card


# --------------------------------------------------------------- helpers ----


def _new_code() -> str:
    while True:
        code = f"AJP-{secrets.randbelow(900_000) + 100_000}"
        if not Booking.objects.filter(code=code).exists():
            return code


def _day_changed(booking: Booking) -> None:
    day = booking.start.astimezone(hours.LOCAL).date()
    live.changed("availability", id=booking.venue_id, day=day.isoformat())


def free_expired_holds(venue: Venue | None = None) -> int:
    """Holds whose time is up no longer keep the hour."""
    late = Booking.objects.filter(state=BookingState.HELD, hold_until__lte=timezone.now())
    if venue:
        late = late.filter(venue=venue)
    freed = list(late)
    Booking.objects.filter(pk__in=[b.pk for b in freed], state=BookingState.HELD).update(
        state=BookingState.EXPIRED
    )
    for booking in freed:
        _day_changed(booking)
    return len(freed)


def staff_ids(venue: Venue) -> list:
    return [venue.owner_id, *venue.staff.values_list("user_id", flat=True)]


def _take(booking: Booking) -> bool:
    """Saves a row that takes an hour. False when the hour is gone."""
    try:
        with transaction.atomic():
            booking.save()
        return True
    except IntegrityError as refused:
        if "booking_no_overlap" in str(refused):
            return False
        raise


# --------------------------------------------------------------- holding ----


def hold(user: User, venue: Venue, start: datetime, minutes: int) -> Booking:
    """Keeps an hour for `user` while they pay."""
    if venue.state != VenueState.ACTIVE:
        raise conflict("venue_closed", "This pitch is not taking bookings.")
    if minutes not in hours.LENGTHS or not hours.fits(venue, start, minutes):
        raise ApiError("bad_time", "The pitch cannot be booked at this time.")
    if start <= timezone.now():
        raise ApiError("in_past", "This time has passed.")
    if start.astimezone(hours.LOCAL).date() > hours.today() + timedelta(days=hours.DAYS_AHEAD):
        raise ApiError("too_far", "Bookings open two weeks ahead.")
    release(user)
    free_expired_holds(venue)
    if Booking.objects.filter(user=user, state=BookingState.HELD).count() >= MOST_HOLDS:
        raise conflict("finish_payment", "Finish the card payment you started first.")
    booking = Booking(
        venue=venue,
        user=user,
        period=(start, start + timedelta(minutes=minutes)),
        minutes=minutes,
        total=hours.price(venue, minutes),
        state=BookingState.HELD,
        hold_until=timezone.now() + HOLD_FOR,
        code=_new_code(),
    )
    with transaction.atomic():
        if not _take(booking):
            raise conflict("slot_taken", "Someone else has just taken this time.")
        booking.refresh_from_db()
        _day_changed(booking)
    return booking


def release(user: User) -> None:
    """Lets go of what this person was holding, unless a card payment for it is
    on its way."""
    from wallet.models import PaymentState

    held = Booking.objects.filter(user=user, state=BookingState.HELD)
    for booking in held.exclude(payments__state=PaymentState.WAITING):
        done = Booking.objects.filter(pk=booking.pk, state=BookingState.HELD).update(
            state=BookingState.EXPIRED
        )
        if done:
            _day_changed(booking)


# ------------------------------------------------------------ confirming ----


@transaction.atomic
def confirm(user: User, booking_id, method: str) -> Booking:
    """Turns a hold into a booking paid from the wallet, or in cash there."""
    booking = (
        Booking.objects.select_for_update(of=("self",))
        .select_related("venue")
        .filter(id=booking_id, user=user)
        .first()
    )
    if booking is None:
        raise not_found("booking")
    if booking.state == BookingState.CONFIRMED:
        return booking  # the same request sent twice
    if booking.state != BookingState.HELD or booking.hold_until <= timezone.now():
        raise conflict("hold_expired", "The five minutes ran out. Choose the time again.")
    if method == PayMethod.CASH:
        waiting = Booking.objects.filter(
            user=user,
            state=BookingState.CONFIRMED,
            method=PayMethod.CASH,
            paid_at=None,
            period__startswith__gt=timezone.now(),
        ).count()
        if waiting >= MOST_CASH_BOOKINGS:
            raise conflict("too_many_cash", "Pay for this one now: two cash bookings are waiting.")
    elif method == PayMethod.WALLET:
        ledger.move(
            user,
            -booking.total,
            EntryKind.PAYMENT,
            f"حجز {booking.venue.name_ar}",
            f"Booking at {booking.venue.name_en or booking.venue.name_ar}",
            ref=booking.code,
            once_key=f"booking:{booking.id}:pay",
        )
        booking.paid_at = timezone.now()
    else:
        raise ApiError("invalid", "Card payments go through /payments/.")
    return _confirmed(booking, method)


def _confirmed(booking: Booking, method: str) -> Booking:
    booking.state = BookingState.CONFIRMED
    booking.method = method
    booking.hold_until = None
    booking.save()
    _day_changed(booking)
    live.changed("bookings", users=[booking.user_id, *staff_ids(booking.venue)])
    when_ar, when_en = spoken_time(booking.start)
    ar, en = booking.venue.name_ar, booking.venue.name_en or booking.venue.name_ar
    notify(
        booking.user_id,
        NoticeKind.BOOKING,
        f"تم تأكيد حجزك في {ar} {when_ar}",
        f"Your booking at {en} {when_en} is confirmed",
        ref_type="booking",
        ref=booking.id,
    )
    for user_id in staff_ids(booking.venue):
        notify(
            user_id,
            NoticeKind.BOOKING,
            f"حجز جديد في {ar} {when_ar} ({booking.code})",
            f"New booking at {en} {when_en} ({booking.code})",
            actor=booking.user,
            ref_type="venueBooking",
            ref=booking.id,
        )
    return booking


def book_for_challenge(user: User, venue: Venue, start: datetime, minutes: int) -> Booking | None:
    """Two captains agreed: takes the hour, to be paid at the pitch. None when
    the pitch is closed or taken then; they can still agree on another."""
    if venue.state != VenueState.ACTIVE or not hours.fits(venue, start, minutes):
        return None
    free_expired_holds(venue)
    booking = Booking(
        venue=venue,
        user=user,
        period=(start, start + timedelta(minutes=minutes)),
        minutes=minutes,
        total=hours.price(venue, minutes),
        state=BookingState.CONFIRMED,
        method=PayMethod.CASH,
        code=_new_code(),
    )
    if not _take(booking):
        return None
    booking.refresh_from_db()
    return _confirmed(booking, PayMethod.CASH)


def settle_card(booking: Booking) -> bool:
    """A card payment for this hold was verified. True when the hour is theirs;
    False when it went to someone else while they were paying."""
    if booking.state == BookingState.CONFIRMED:
        return True
    if booking.state not in (BookingState.HELD, BookingState.EXPIRED):
        return False
    if booking.start <= timezone.now():
        return False
    if booking.state == BookingState.EXPIRED:
        free_expired_holds(booking.venue)
    booking.state = BookingState.CONFIRMED
    booking.paid_at = timezone.now()
    if not _take(booking):
        return False
    _confirmed(booking, PayMethod.CARD)
    return True


# ------------------------------------------------------------ cancelling ----


def refund_for(booking: Booking, at: datetime | None = None) -> int:
    """All of it until six hours before kick-off, half after that."""
    if booking.paid_at is None:
        return 0
    left = booking.start - (at or timezone.now())
    if left >= FULL_REFUND_BEFORE:
        return booking.total
    return booking.total // 2 if left > timedelta(0) else 0


@transaction.atomic
def cancel(user: User, booking_id) -> Booking:
    booking = (
        Booking.objects.select_for_update(of=("self",))
        .select_related("venue")
        .filter(id=booking_id, user=user)
        .first()
    )
    if booking is None:
        raise not_found("booking")
    if booking.state != BookingState.CONFIRMED or booking.start <= timezone.now():
        raise conflict("not_cancellable", "This booking can no longer be cancelled.")
    return _cancelled(booking, user, refund_for(booking))


def cancel_with_match(booking: Booking, by: User) -> None:
    """The match on this booking was called off, so the hour is given back."""
    if booking.state == BookingState.CONFIRMED and booking.start > timezone.now():
        _cancelled(booking, by, refund_for(booking))


def _cancelled(booking: Booking, by: User, refund: int) -> Booking:
    booking.state = BookingState.CANCELLED
    booking.cancelled_at = timezone.now()
    booking.cancelled_by = by
    booking.refunded = refund
    booking.save()
    if refund:
        ledger.move(
            booking.user,
            refund,
            EntryKind.REFUND,
            f"استرداد حجز {booking.venue.name_ar}",
            f"Refund: {booking.venue.name_en or booking.venue.name_ar}",
            ref=booking.code,
            once_key=f"booking:{booking.id}:refund",
        )
    by_player = by.id == booking.user_id
    back_ar = f" وأُعيد {refund} د.ل إلى محفظتك" if refund else ""
    back_en = f"; LYD {refund} went back to your wallet" if refund else ""
    notify(
        booking.user_id,
        NoticeKind.BOOKING,
        (f"أُلغي حجزك {booking.code}" if by_player else f"ألغى {booking.venue.name_ar} حجزك {booking.code}")
        + back_ar,
        (
            f"Booking {booking.code} was cancelled"
            if by_player
            else f"{booking.venue.name_en or booking.venue.name_ar} cancelled your booking {booking.code}"
        )
        + back_en,
        ref_type="booking",
        ref=booking.id,
    )
    if by_player:
        for user_id in staff_ids(booking.venue):
            notify(
                user_id,
                NoticeKind.BOOKING,
                f"أُلغي الحجز {booking.code} في {booking.venue.name_ar}",
                f"Booking {booking.code} at {booking.venue.name_en or booking.venue.name_ar} was cancelled",
                actor=booking.user,
                ref_type="venueBooking",
                ref=booking.id,
            )
    _day_changed(booking)
    live.changed("bookings", users=[booking.user_id, *staff_ids(booking.venue)])
    match = getattr(booking, "match", None)
    if match:
        from matches import service as matches

        matches.pitch_lost(match)
    return booking


# ---------------------------------------------------- the pitch's own day ----


def may_run(user: User, venue: Venue) -> bool:
    return user.is_staff or venue.owner_id == user.id or venue.staff.filter(user=user).exists()


def _for_staff(user: User, booking_id) -> Booking:
    booking = (
        Booking.objects.select_for_update(of=("self",)).select_related("venue").filter(id=booking_id).first()
    )
    if booking is None or not may_run(user, booking.venue):
        raise not_found("booking")
    return booking


def close_time(user: User, venue: Venue, start: datetime, minutes: int, form: dict) -> Booking:
    """The pitch writes in an hour itself: a phone booking, maintenance, …"""
    if not may_run(user, venue):
        raise forbidden()
    if start.minute % 30 or start + timedelta(minutes=minutes) <= timezone.now():
        raise ApiError("bad_time", "Choose a time that has not passed.")
    free_expired_holds(venue)
    booking = Booking(
        venue=venue,
        period=(start, start + timedelta(minutes=minutes)),
        minutes=minutes,
        state=BookingState.BLOCKED,
        code=_new_code(),
        note=form.get("note", ""),
        guest_name=form.get("guest_name", ""),
        guest_phone=form.get("guest_phone", ""),
        total=form.get("total", 0),
    )
    with transaction.atomic():
        if not _take(booking):
            raise conflict("slot_taken", "There is a booking at this time.")
        booking.refresh_from_db()
        _day_changed(booking)
        live.changed("bookings", users=staff_ids(venue))
    return booking


@transaction.atomic
def staff_action(user: User, booking_id, action: str) -> Booking:
    """What the pitch can do with a booking: take the cash, note that nobody
    came, cancel it with a full refund, or open an hour it had closed."""
    booking = _for_staff(user, booking_id)
    now = timezone.now()
    if action == "open" and booking.state == BookingState.BLOCKED:
        booking.state = BookingState.CANCELLED
        booking.cancelled_at, booking.cancelled_by = now, user
    elif action == "paid" and booking.state in (BookingState.CONFIRMED, BookingState.BLOCKED):
        booking.paid_at = booking.paid_at or now
    elif action == "no_show" and booking.state == BookingState.CONFIRMED and booking.start <= now:
        booking.state = BookingState.NO_SHOW
    elif action == "cancel" and booking.state == BookingState.CONFIRMED and booking.start > now:
        return _cancelled(booking, user, booking.total if booking.paid_at else 0)
    else:
        raise conflict("not_possible", "This cannot be done with this booking.")
    booking.save()
    _day_changed(booking)
    live.changed("bookings", users=[booking.user_id, *staff_ids(booking.venue)])
    return booking


# ---------------------------------------------------------- availability ----


def busy(venues, start: datetime, end: datetime, viewer: User | None) -> dict:
    """What is taken between two instants: {venue id: [{start, end, state}]}.
    Who booked is never said, only whether it was the viewer."""
    now = timezone.now()
    rows = Booking.objects.filter(
        venue__in=venues, state__in=TAKES_THE_HOUR, period__overlap=(start, end)
    ).exclude(Q(state=BookingState.HELD, hold_until__lte=now))
    out: dict[str, list] = {}
    for b in rows.order_by("period"):
        mine = viewer is not None and b.user_id == viewer.id
        if b.state == BookingState.HELD:
            if mine:
                continue  # your own hold does not stand in your way
            state = "held"
        else:
            state = "mine" if mine else "booked"
        out.setdefault(str(b.venue_id), []).append({"start": b.start, "end": b.end, "state": state})
    return out
