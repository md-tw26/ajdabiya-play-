"""Checks that hold for the whole API, so a new address cannot forget them."""

import json
import uuid

import pytest
from django.contrib import admin
from django.core.management import call_command
from django.db import connection
from django.test.utils import CaptureQueriesContext
from django.urls import reverse

from accounts.models import User
from config.urls import api
from tests.conftest import PASSWORD

pytestmark = pytest.mark.django_db
V1 = "/api/v1/"

# What someone without an account may read. Everything else needs one.
PUBLIC = {
    "setup/", "health/", "auth/username/", "availability/", "search/",
    "people/suggested/", "people/@<str:username>/", "people/<uuid:user_id>/",
    "people/<uuid:user_id>/followers/", "people/<uuid:user_id>/following/",
    "people/<uuid:user_id>/posts/", "people/<uuid:user_id>/matches/",
    "posts/", "posts/popular/", "posts/<uuid:post_id>/", "posts/<uuid:post_id>/comments/",
    "tags/", "tags/<str:tag>/", "stories/",
    "venues/", "venues/<uuid:venue_id>/", "venues/<uuid:venue_id>/reviews/",
    "teams/", "teams/<uuid:team_id>/", "teams/<uuid:team_id>/matches/",
    "matches/", "matches/<uuid:match_id>/", "tournaments/", "tournaments/<uuid:tournament_id>/",
}  # fmt: skip
# Ways in. They check a password, a code or a key themselves.
DOORS = {
    "auth/sign-in/", "auth/refresh/", "auth/sign-up/", "auth/sign-up/verify/", "auth/code/resend/",
    "auth/password/reset/", "auth/password/reset/check/", "auth/password/reset/finish/", "payments/webhook/",
}  # fmt: skip


def address(pattern) -> str:
    """A real address for a route, with made-up ids in it."""
    text = str(pattern.pattern)
    made_up = {
        "<int:link_id>": "123",
        "<str:username>": "nobody",
        "<str:tag>": "x",
        "<str:day>": "2026-01-01",
        "(?P<post_id>[0-9a-f-]{36})": str(uuid.uuid4()),
        "(?P<booking_id>[0-9a-f-]{36})": str(uuid.uuid4()),
        "(?P<what>like|save|hide)": "like",
        "(?P<action>paid|no_show|cancel|open)": "paid",
    }
    for mark, value in made_up.items():
        text = text.replace(mark, value)
    while "<uuid:" in text:
        start = text.index("<uuid:")
        text = text[:start] + str(uuid.uuid4()) + text[text.index(">", start) + 1 :]
    return V1 + text.strip("^$")


ROUTES = [pytest.param(p, id=str(p.pattern)) for p in api]


def methods(pattern) -> list[str]:
    return [m for m in pattern.callback.cls.http_method_names if m not in ("options", "head")]


@pytest.mark.parametrize("route", ROUTES)
def test_what_a_guest_may_do(client_of, route):
    name, guest = str(route.pattern), client_of()
    for method in methods(route):
        answer = getattr(guest, method)(address(route), {}, format="json")
        if name in DOORS or (name in PUBLIC and method == "get"):
            assert answer.status_code != 401 or name in DOORS
        else:
            assert answer.status_code == 401, f"{method} {name} answered {answer.status_code}"
            assert answer.json()["error"]["code"] == "sign_in_required"


RUBBISH = [
    {},
    {
        "amount": "x",
        "at": "tomorrow",
        "start": "x",
        "venue_id": "1",
        "user_id": None,
        "text": {"a": 1},
        "score_a": -1,
    },
    {
        "text": "a\u0000b",
        "name": "\u0000",
        "message": "\u0000",
        "subject": "\u0000",
        "category": "\u0000",
        "kind": "text",
    },
    {
        "players": [{"user_id": 1}],
        "marks": "x",
        "poll_options": {"a": 1},
        "recruit": [],
        "accept": "maybe",
        "kind": "poll",
    },
]


@pytest.mark.parametrize("route", ROUTES)
def test_rubbish_never_breaks_the_server(client_of, person, route):
    c = client_of(person(money=100, role="venueOwner"))
    for method in methods(route):
        for body in RUBBISH if method != "get" else [{}]:
            c.raise_request_exception = False
            answer = getattr(c, method)(address(route), body, format="json")
            assert answer.status_code < 500, f"{method} {route.pattern} {body}: {answer.content[:300]}"
            if answer.status_code >= 400:
                problem = json.loads(answer.content)["error"]
                assert problem["code"] and problem["message"], "every refusal says why"


@pytest.mark.parametrize(
    "query", ["?limit=abc", "?cursor=%00", "?cursor=x&limit=-5", "?q=%00", "?before=x", "?page=x"]
)
def test_odd_questions(client_of, person, query):
    c = client_of(person())
    for name in (
        "posts/",
        "notifications/",
        "search/",
        "wallet/",
        "bookings/",
        "venues/",
        "matches/",
        "threads/",
        "tags/",
    ):
        assert c.get(f"{V1}{name}{query}").status_code < 500, name


@pytest.fixture
def sample_world(settings):
    settings.DEBUG = True  # the sample data refuses to go into a live server
    call_command("seed_demo", verbosity=0)
    settings.DEBUG = False
    return User.objects.get(email="demo@ajdabiyaplay.ly")


LISTS = {
    "posts/": 30, "stories/": 20, "threads/": 25, "notifications/": 20, "matches/": 20, "venues/": 20,
    "teams/": 20, "tournaments/": 25, "challenges/": 20, "bookings/": 20, "wallet/": 15, "me/": 20,
    "people/suggested/": 25, "manage/venues/": 20, "tags/": 15, "search/?q=ا": 28,
}  # fmt: skip


def test_lists_do_not_ask_row_by_row(sample_world, client_of):
    """A list may use a fixed number of queries, never one per row."""
    c = client_of(sample_world)
    c.get(f"{V1}posts/")
    slow = {}
    for name, most in LISTS.items():
        with CaptureQueriesContext(connection) as used:
            assert c.get(f"{V1}{name}").status_code == 200
        if len(used) > most:
            slow[name] = len(used)
    assert not slow, slow


def test_private_things_stay_out_of_public_answers(sample_world, client_of):
    """No list shows a phone number, an email or anything of a password."""
    c = client_of()
    texts = [
        c.get(f"{V1}{name}").content.decode()
        for name in ("posts/", "people/suggested/", "teams/", "matches/", "search/?q=ا")
    ]
    for user in User.objects.exclude(phone=None):
        for text in texts:
            assert user.phone not in text and user.password not in text
            assert not user.email or user.email not in text


def test_the_description_of_the_api(client_of):
    answer = client_of().get("/api/schema/?format=json")
    assert answer.status_code == 200
    described = json.loads(answer.content)["paths"]
    assert len(described) >= len(api) - 5
    for path, operations in described.items():
        for method, operation in operations.items():
            assert operation.get("description"), f"{method} {path} is not explained"
    assert client_of().get("/api/docs/").status_code == 200


def test_every_page_of_the_admin_site(sample_world, client, rf):
    boss = User.objects.get(is_superuser=True)
    request = rf.get("/admin/")
    request.user = boss
    client.force_login(boss)
    assert client.get("/admin/").status_code == 200
    for model, site in admin.site._registry.items():
        base = f"admin:{model._meta.app_label}_{model._meta.model_name}"
        page = client.get(reverse(f"{base}_changelist"))
        assert page.status_code == 200, base
        assert client.get(reverse(f"{base}_changelist"), {"q": "ا"}).status_code == 200, base
        row = site.get_queryset(request).first()
        if row is not None:
            assert client.get(reverse(f"{base}_change", args=[row.pk])).status_code == 200, base


def test_the_admin_site_is_for_staff(client, person):
    user = person()
    assert client.login(username=user.phone, password=PASSWORD)
    assert client.get("/admin/", follow=False).status_code == 302


def test_security_headers(client_of):
    answer = client_of().get(f"{V1}health/")
    assert answer["X-Content-Type-Options"] == "nosniff" and answer["X-Frame-Options"] == "DENY"
