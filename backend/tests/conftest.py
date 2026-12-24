"""Shared helpers. The tests run on a real PostgreSQL: the rules that matter
most (no double booking, no negative wallet) live in the database."""

import itertools
from datetime import datetime, timedelta

import pytest
from django.core.cache import cache
from rest_framework.test import APIClient

from accounts import tokens
from accounts.models import User
from bookings.hours import LOCAL, today
from core.models import City
from teams.models import Team, TeamMember
from venues.models import Venue
from wallet import ledger
from wallet.models import EntryKind

PASSWORD = "Play@2026"
_numbers = itertools.count(1000)


@pytest.fixture(autouse=True)
def _calm(settings, tmp_path):
    """No speed limits, no real files, a clean cache."""
    settings.PASSWORD_HASHERS = ["django.contrib.auth.hashers.MD5PasswordHasher"]
    settings.MEDIA_ROOT = tmp_path
    settings.SECURE_SSL_REDIRECT = False
    settings.REST_FRAMEWORK = {
        **settings.REST_FRAMEWORK,
        "DEFAULT_THROTTLE_RATES": dict.fromkeys(
            settings.REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"], "100000/min"
        ),
    }
    from rest_framework.throttling import SimpleRateThrottle

    SimpleRateThrottle.THROTTLE_RATES = settings.REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]
    cache.clear()


def home() -> City:
    """The starting city. Tests with real transactions empty the tables after
    themselves, the city included, so it may have to be put back."""
    return City.objects.get_or_create(
        slug="ajdabiya", defaults={"name_ar": "أجدابيا", "name_en": "Ajdabiya", "position": 0}
    )[0]


@pytest.fixture
def person(db):
    """person("Ali", money=100) → a ready account."""

    def make(name="Player", *, money=0, **fields) -> User:
        n = next(_numbers)
        fields.setdefault("username", f"user{n}")
        fields.setdefault("city", home())
        user = User.objects.create_user(f"+21891000{n}", PASSWORD, name=name, profile_done=True, **fields)
        if money:
            ledger.move(user, money, EntryKind.TOP_UP, "شحن", "Top-up", once_key=f"test:{n}")
        return user

    return make


@pytest.fixture
def client_of():
    """client_of(user) → an HTTP client signed in as that person."""

    def make(user=None) -> APIClient:
        client = APIClient()
        if user:
            client.credentials(HTTP_AUTHORIZATION=f"Bearer {tokens.open_session(user)['access']}")
        return client

    return make


@pytest.fixture
def pitch(person):
    def make(**fields) -> Venue:
        fields.setdefault("owner", person("Owner", role="venueOwner"))
        fields.setdefault("city", home())
        return Venue.objects.create(
            **{
                "name_ar": "ملعب الواحة",
                "name_en": "Al-Waha",
                "price_per_hour": 120,
                "open_hour": 8,
                "close_hour": 26,
                "state": "active",
                **fields,
            }
        )

    return make


@pytest.fixture
def team_of():
    """team_of(captain, player, …) → a team led by the first of them."""

    def make(captain, *players, name="نسور", vice=None) -> Team:
        team = Team.objects.create(name_ar=name, name_en=name, short_name="NSR", city=captain.city)
        for number, user in enumerate([captain, *players], start=1):
            role = "captain" if user == captain else "vice" if user == vice else "player"
            TeamMember.objects.create(team=team, user=user, role=role, number=number)
        return team

    return make


def at(days: int, hour: int) -> datetime:
    """An hour of a day counted from today, in Libya."""
    return datetime.combine(today() + timedelta(days=days), datetime.min.time(), LOCAL) + timedelta(
        hours=hour
    )


def code(response) -> str:
    return response.json()["error"]["code"]
