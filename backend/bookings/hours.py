"""Opening hours and the times a pitch can be booked at.

All arithmetic is in Libyan time (settings.TIME_ZONE), whatever clock the
phone or the server is set to; the database stores the exact instant.
"""

from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from django.conf import settings
from django.utils import timezone

from venues.models import Venue

LOCAL = ZoneInfo(settings.TIME_ZONE)
LENGTHS = (60, 90, 120)
DAYS_AHEAD = 14


def today() -> date:
    return timezone.now().astimezone(LOCAL).date()


def opens(venue: Venue, day: date) -> datetime:
    return datetime.combine(day, time(venue.open_hour), LOCAL)


def closes(venue: Venue, day: date) -> datetime:
    """A closing hour past 24 runs into the next night: 26 is 2 a.m."""
    return datetime.combine(day, time(0), LOCAL) + timedelta(hours=venue.close_hour)


def fits(venue: Venue, start: datetime, minutes: int) -> bool:
    """Whether a booking starts on the hour and stays inside opening hours.

    Just after midnight a pitch may still be running on yesterday's hours."""
    local = start.astimezone(LOCAL)
    if (local.minute, local.second, local.microsecond) != (0, 0, 0):
        return False
    end = start + timedelta(minutes=minutes)
    return any(
        opens(venue, day) <= start and end <= closes(venue, day)
        for day in (local.date(), local.date() - timedelta(days=1))
    )


def price(venue: Venue, minutes: int) -> int:
    """Half a dinar rounds up, as in the app."""
    return (venue.price_per_hour * minutes + 30) // 60
