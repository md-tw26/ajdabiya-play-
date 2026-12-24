from bookings.models import Booking, BookingState
from core.bundle import Bundle


def present_booking(b: Booking, bundle: Bundle) -> dict:
    """A booking as the person who made it sees it."""
    match = getattr(b, "match", None)
    return {
        "id": str(b.id),
        "venue_id": bundle.venue(b.venue_id),
        "user_id": bundle.user(b.user_id),
        "start": b.start,
        "minutes": b.minutes,
        "state": b.state,
        "hold_until": b.hold_until if b.state == BookingState.HELD else None,
        "total": b.total,
        "method": b.method or None,
        "paid": b.paid_at is not None,
        "code": b.code,
        "refunded": b.refunded,
        "match_id": str(match.id) if match else None,
        "at": b.created_at,
    }


def present_for_staff(b: Booking, bundle: Bundle) -> dict:
    """The same, with what the pitch needs to know to receive the group."""
    customer = b.user
    return {
        **present_booking(b, bundle),
        "note": b.note,
        "guest_name": b.guest_name or (customer.name if customer else ""),
        "guest_phone": b.guest_phone or (customer.phone if customer else "") or "",
    }
