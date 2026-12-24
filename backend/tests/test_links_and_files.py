"""The pages behind shared links, and handing out files in pieces."""

import re
from pathlib import Path

import pytest
from django.conf import settings as project

from core.text import spoken_clock, spoken_time
from matches.models import Match
from tests.conftest import at
from tests.test_social import picture, write

V1 = "/api/v1"


@pytest.mark.django_db
def test_a_shared_post_opens_for_anyone_and_stays_harmless(client, client_of, person):
    author = person("سالم")
    post = write(client_of(author), "تمرين <script>alert(1)</script>")
    page = client.get(f"/p/{post['id']}")
    html = page.content.decode()
    assert page.status_code == 200 and "سالم" in html
    assert "<script" not in html and "&lt;script&gt;" in html
    assert f"ajdabiyaplay://open/p/{post['id']}" in html
    assert (
        "script-src" not in page["Content-Security-Policy"]
        and "default-src 'none'" in page["Content-Security-Policy"]
    )


@pytest.mark.django_db
def test_shared_links_tell_nothing_private(client, client_of, person, pitch):
    quiet = person("هادئ", private_account=True)
    post = write(client_of(quiet), "للأصدقاء فقط")
    page = client.get(f"/p/{post['id']}")
    assert page.status_code == 404
    assert "للأصدقاء" not in page.content.decode() and "هادئ" not in page.content.decode()
    assert client.get(f"/v/{pitch(state='pending').id}").status_code == 404
    assert client.get("/u/nobody_here").status_code == 404
    gone = person("راحل", is_active=False)
    assert client.get(f"/u/{gone.username}").status_code == 404


@pytest.mark.django_db
def test_every_kind_of_link(client, person, pitch):
    owner, field = person("منظم"), pitch()
    match = Match.objects.create(created_by=owner, venue=field, start=at(1, 21), players_needed=10)
    for address, words in (
        (f"/u/{owner.username}", "منظم"),
        (f"/v/{field.id}", "120 د.ل للساعة"),
        (f"/m/{match.id}", "الساعة 9:00 م"),
    ):
        page = client.get(address)
        assert page.status_code == 200 and words in page.content.decode(), address
    match.state = "cancelled"
    match.save()
    assert client.get(f"/m/{match.id}").status_code == 404


def _body(answer) -> bytes:
    return b"".join(answer) if answer.streaming else answer.content


@pytest.mark.django_db
@pytest.mark.filterwarnings("ignore:StreamingHttpResponse")
def test_files_come_whole_or_in_pieces(client, client_of, person):
    sent = client_of(person()).post(f"{V1}/uploads/", {"file": picture()}, format="multipart")
    address = "/media/" + sent.json()["upload"]["url"].split("/media/")[1]
    whole = client.get(address)
    data = _body(whole)
    assert whole.status_code == 200 and whole["Content-Type"] == "image/jpeg"
    assert whole["Accept-Ranges"] == "bytes" and int(whole["Content-Length"]) == len(data)

    for asked, part in (("bytes=0-9", data[:10]), ("bytes=100-", data[100:]), ("bytes=-7", data[-7:])):
        piece = client.get(address, headers={"Range": asked})
        assert piece.status_code == 206 and _body(piece) == part, asked
    assert client.get(address, headers={"Range": f"bytes={len(data)}-"}).status_code == 416
    assert client.head(address).status_code == 200
    assert client.post(address).status_code == 405
    for outside in (
        "/media/../config/settings.py",
        "/media/%2e%2e/.env",
        "/media/none.jpg",
        "/media/notes.txt",
    ):
        assert client.get(outside).status_code == 404, outside


@pytest.mark.django_db
def test_a_photo_post_needs_a_photo_and_a_clip_post_a_clip(client_of, person):
    c = client_of(person())
    photo = c.post(f"{V1}/uploads/", {"file": picture()}, format="multipart").json()["upload"]["id"]

    def problem(**post):
        return c.post(f"{V1}/posts/", {"text": "x", **post}, format="json").json()["error"]["code"]

    assert problem(kind="image") == "upload_missing"
    assert problem(kind="highlight") == "upload_missing"
    assert problem(kind="highlight", media_id=photo) == "upload_missing", "a photo is not a clip"
    assert write(c, "x", kind="image", media_id=photo)["media"]["kind"] == "image"


@pytest.mark.django_db
def test_popular_shows_what_people_liked_and_guests_may_look(client, client_of, person):
    author, quiet = person(), person(private_account=True)
    c = client_of(author)

    def photo(by, text):
        upload = by.post(f"{V1}/uploads/", {"file": picture((60, 40))}, format="multipart").json()["upload"]
        return write(by, text, kind="image", media_id=upload["id"])["id"]

    first, second = photo(c, "أول"), photo(c, "ثانٍ")
    hidden = photo(client_of(quiet), "خاص")
    write(c, "نص بلا صورة")
    assert client_of(person()).put(f"{V1}/posts/{first}/like/").status_code == 204
    shown = [p["id"] for p in client.get(f"{V1}/posts/popular/").json()["posts"]]
    assert shown == [first, second] and hidden not in shown


@pytest.mark.django_db
def test_ready_accounts_are_offered_only_while_developing(client, person, settings):
    person("يوسف", username="youssef.mb")
    settings.DEBUG = True
    assert client.get(f"{V1}/setup/").json()["demo"][0]["identifier"] == "youssef.mb"
    settings.DEBUG = False
    assert client.get(f"{V1}/setup/").json()["demo"] == []


@pytest.mark.django_db
def test_my_own_post_is_not_news_to_me(client_of, person, monkeypatch, django_capture_on_commit_callbacks):
    """The app hides "new posts" for the one it has just sent; it knows by `by`."""
    from realtime import live

    heard = []
    monkeypatch.setattr(live, "to_everyone", heard.append)
    author = person()
    with django_capture_on_commit_callbacks(execute=True):
        write(client_of(author))
    assert [e["by"] for e in heard if e.get("topic") == "feed"] == [str(author.id)]


def test_times_in_notifications_read_like_the_app():
    from datetime import datetime

    from bookings.hours import LOCAL

    when = datetime(2026, 12, 25, 21, 5, tzinfo=LOCAL)
    assert spoken_clock(when) == ("9:05 م", "9:05 PM")
    assert spoken_time(when)[0] == "يوم الجمعة 25 ديسمبر الساعة 9:05 م"
    assert spoken_time(when)[1] == "on Friday 25 December at 9:05 PM"
    assert spoken_clock(when.replace(hour=0)) == ("12:05 ص", "12:05 AM")


def test_the_app_has_words_for_every_error():
    """Every code the server can answer with has a sentence in the app."""
    words = project.BASE_DIR.parent / "app" / "lib" / "shared" / "failure_text.dart"
    if not words.exists():
        pytest.skip("the app is not next to the server")
    known = set(re.findall(r"'([a-z_]+)':\s*Bi\(", words.read_text(encoding="utf-8")))
    raised = set()
    for file in Path(project.BASE_DIR).rglob("*.py"):
        if {"tests", "migrations", ".venv", "venv"} & set(file.parts):
            continue
        source = file.read_text(encoding="utf-8")
        raised |= set(re.findall(r"(?:ApiError|conflict|_body)\(\s*\"([a-z_]+)\"", source))
    assert len(raised) > 60, "the search itself still finds the codes"
    # Answers to the payment company, and to the test card on a live server.
    not_for_the_app = {"bad_signature", "not_sandbox"}
    assert raised - known - not_for_the_app == set()
