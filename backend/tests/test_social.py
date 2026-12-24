import io
from datetime import timedelta

import pytest
from django.core.files.uploadedfile import SimpleUploadedFile
from django.utils import timezone
from PIL import Image

from notifications.models import Notification
from social.models import Post, Story
from tests.conftest import at, code

pytestmark = pytest.mark.django_db
V1 = "/api/v1"


def write(client, text="مرحباً", **more):
    answer = client.post(f"{V1}/posts/", {"kind": "text", "text": text, **more}, format="json")
    assert answer.status_code == 201, answer.json()
    return answer.json()["post"]


def picture(size=(2400, 1200), kind="PNG", gps=False) -> SimpleUploadedFile:
    image, out = Image.new("RGB", size, (200, 40, 90)), io.BytesIO()
    more = {}
    if gps:
        exif = Image.Exif()
        exif[0x010E] = "taken at home"
        more = {"exif": exif}
    image.save(out, kind, **more)
    return SimpleUploadedFile(f"x.{kind.lower()}", out.getvalue())


def test_everyone_sees_a_post_and_guests_only_read(client_of, person):
    write(client_of(person()), "أول منشور #كرة_القدم")
    guest = client_of()
    posts = guest.get(f"{V1}/posts/").json()
    assert posts["posts"][0]["text"] == "أول منشور #كرة_القدم"
    assert posts["included"]["users"][0]["id"] == posts["posts"][0]["author_id"], "the author comes along"
    assert guest.post(f"{V1}/posts/", {"kind": "text", "text": "x"}).status_code == 401
    assert guest.put(f"{V1}/posts/{posts['posts'][0]['id']}/like/").status_code == 401


def test_feed_pages_do_not_repeat_or_skip(client_of, person):
    c = client_of(person())
    made = [write(c, f"رقم {i}")["id"] for i in range(7)]
    first = c.get(f"{V1}/posts/?limit=3").json()
    write(c, "وصل أثناء التصفح")
    second = c.get(f"{V1}/posts/?limit=3&cursor={first['next']}").json()
    third = c.get(f"{V1}/posts/?limit=3&cursor={second['next']}").json()
    seen = [p["id"] for page in (first, second, third) for p in page["posts"]]
    assert seen == made[::-1] and third["next"] is None


def test_liking_twice_counts_once_and_tells_once(client_of, person):
    author, fan = person(), person("Fan")
    post, f = write(client_of(author)), client_of(fan)
    for _ in range(3):
        assert f.put(f"{V1}/posts/{post['id']}/like/").status_code == 204
    shown = f.get(f"{V1}/posts/{post['id']}/").json()["post"]
    assert (shown["likes"], shown["liked"]) == (1, True)
    f.delete(f"{V1}/posts/{post['id']}/like/")
    f.put(f"{V1}/posts/{post['id']}/like/")
    assert Notification.objects.filter(user=author, kind="like").count() == 1
    client_of(author).put(f"{V1}/posts/{post['id']}/like/")
    assert not Notification.objects.filter(user=author, actor=author).exists(), "not about yourself"


def test_saving_and_hiding(client_of, person):
    post, c = write(client_of(person())), client_of(person())
    c.put(f"{V1}/posts/{post['id']}/save/")
    assert [p["id"] for p in c.get(f"{V1}/posts/saved/").json()["posts"]] == [post["id"]]
    c.put(f"{V1}/posts/{post['id']}/hide/")
    assert c.get(f"{V1}/posts/").json()["posts"] == []
    c.delete(f"{V1}/posts/{post['id']}/hide/")
    assert len(c.get(f"{V1}/posts/").json()["posts"]) == 1


def test_polls(client_of, person):
    c, voter = client_of(person()), client_of(person())
    assert (
        code(c.post(f"{V1}/posts/", {"kind": "poll", "text": "؟", "poll_options": ["a"]}, format="json"))
        == "bad_poll"
    )
    poll = write(c, "متى؟", kind="poll", poll_options=["الخميس", "الجمعة"], poll_days=2)
    url, option = f"{V1}/posts/{poll['id']}/vote/", poll["poll"]["options"][1]["id"]
    voted = voter.post(url, {"option_id": option}).json()["post"]["poll"]
    assert [o["text"] for o in voted["options"]] == ["الخميس", "الجمعة"], "in the order they were written"
    assert voted["voted"] == option and [o["votes"] for o in voted["options"]] == [0, 1]
    assert code(voter.post(url, {"option_id": poll["poll"]["options"][0]["id"]})) == "already_voted"
    Post.objects.update(poll_ends_at=timezone.now())
    assert code(c.post(url, {"option_id": option})) == "poll_closed"


def test_player_wanted(client_of, person, pitch):
    host, first, second = person("Host"), person("One"), person("Two")
    card = {
        "position": "gk",
        "spots": 1,
        "at": at(2, 20).isoformat(),
        "venue_id": str(pitch().id),
        "price": 15,
    }
    post = write(client_of(host), "نحتاج حارس", kind="recruit", recruit=card)
    url = f"{V1}/posts/{post['id']}/join/"
    for user in (first, second):
        assert client_of(user).put(url).json()["post"]["recruit"]["asked"] == "pending"
    asks = [n for n in client_of(host).get(f"{V1}/notifications/").json()["notifications"] if n["actionable"]]
    assert len(asks) == 2 and {n["ref_type"] for n in asks} == {"recruit"}
    answer = client_of(host).post(f"{V1}/recruit-requests/{asks[0]['ref']}/", {"accept": True})
    assert answer.status_code == 204
    full = client_of(host).post(f"{V1}/recruit-requests/{asks[1]['ref']}/", {"accept": True})
    assert code(full) == "full"
    assert (
        client_of(first).post(f"{V1}/recruit-requests/{asks[1]['ref']}/", {"accept": True}).status_code == 404
    )
    shown = client_of(second).get(f"{V1}/posts/{post['id']}/").json()["post"]["recruit"]
    assert (shown["joined"], shown["asked"]) == (1, "accepted")


def test_only_the_author_changes_a_post(client_of, person):
    mine, other = client_of(person()), client_of(person())
    post = write(mine, "قديم #أ")
    assert other.patch(f"{V1}/posts/{post['id']}/", {"text": "x"}).status_code == 403
    assert other.delete(f"{V1}/posts/{post['id']}/").status_code == 403
    changed = mine.patch(f"{V1}/posts/{post['id']}/", {"text": "جديد #ب"}).json()["post"]
    assert changed["text"] == "جديد #ب" and changed["edited"]
    assert (
        mine.get(f"{V1}/tags/أ/").json()["posts"] == []
        and len(mine.get(f"{V1}/tags/ب/").json()["posts"]) == 1
    )
    assert mine.delete(f"{V1}/posts/{post['id']}/").status_code == 204
    assert mine.get(f"{V1}/posts/{post['id']}/").status_code == 404


def test_comments_answers_and_mentions(client_of, person):
    author, talker, named = person("Author"), person("Talker"), person("Named", username="Named.One")
    post = write(client_of(author))
    url, t = f"{V1}/posts/{post['id']}/comments/", client_of(talker)
    top = t.post(url, {"text": "رائع @named.one"}, format="json").json()["comment"]
    reply = (
        client_of(author).post(url, {"text": "شكراً", "parent_id": top["id"]}, format="json").json()["comment"]
    )
    deeper = t.post(url, {"text": "عفواً", "parent_id": reply["id"]}, format="json").json()["comment"]
    assert deeper["parent_id"] == top["id"], "answers stay one level deep"
    kinds = {(n.user.name, n.kind) for n in Notification.objects.all()}
    assert {("Author", "comment"), ("Named", "mention"), ("Talker", "comment")} <= kinds
    assert client_of(author).get(f"{V1}/posts/{post['id']}/").json()["post"]["comments"] == 3
    assert client_of(named).delete(f"{V1}/comments/{top['id']}/").status_code == 403
    assert client_of(author).delete(f"{V1}/comments/{top['id']}/").status_code == 204, "under your own post"
    assert client_of(author).get(url).json()["comments"] == [], "its answers go with it"


def test_tags_ignore_spelling(client_of, person):
    c = client_of(person())
    write(c, "يوم جميل #أجدابيا_بلاي")
    write(c, "مباراة #اجدابيا_بلاي #كرة")
    tags = c.get(f"{V1}/tags/").json()["tags"]
    assert tags[0]["posts"] == 2 and len(tags) == 2
    assert len(c.get(f"{V1}/tags/أجدابيا_بلاي/").json()["posts"]) == 2


def test_stories_last_a_day(client_of, person):
    author, friend = person("Author"), person()
    a, f = client_of(author), client_of(friend)
    a.post(f"{V1}/stories/", {"kind": "gradient", "caption": "صباح الخير", "art": 2})
    group = f.get(f"{V1}/stories/").json()["groups"][0]
    assert group["seen"] is False and group["items"][0]["viewers"] is None
    f.put(f"{V1}/stories/of/{author.id}/seen/")
    assert f.get(f"{V1}/stories/").json()["groups"][0]["seen"] is True
    assert a.get(f"{V1}/stories/").json()["groups"][0]["items"][0]["viewers"] == 1
    assert f.delete(f"{V1}/stories/{group['items'][0]['id']}/").status_code == 403
    Story.objects.update(created_at=timezone.now() - timedelta(hours=25))
    assert f.get(f"{V1}/stories/").json()["groups"] == []


def test_pictures_are_drawn_again(client_of, person):
    c = client_of(person())
    sent = c.post(f"{V1}/uploads/", {"file": picture(gps=True, kind="JPEG")}, format="multipart")
    upload = sent.json()["upload"]
    assert (upload["width"], upload["height"]) == (1600, 800)
    from uploads.models import Upload

    stored = Image.open(Upload.objects.get().file)
    assert stored.format == "JPEG" and not stored.getexif(), "nothing hidden stays in the file"
    post = write(c, "صورة", kind="image", media_id=upload["id"])
    assert post["media"]["url"].endswith(".jpg") and post["media"]["thumb"]
    thief = client_of(person()).post(
        f"{V1}/posts/", {"kind": "image", "text": "x", "media_id": upload["id"]}, format="json"
    )
    assert code(thief) == "upload_missing", "an upload belongs to whoever sent it"


def test_phone_photos_with_a_second_picture_inside(client_of, person):
    """Many phones save an MPO: a JPEG with an extra picture after it."""
    out = io.BytesIO()
    first, second = Image.new("RGB", (800, 600), "green"), Image.new("RGB", (400, 300), "red")
    first.save(out, "MPO", save_all=True, append_images=[second])
    file = SimpleUploadedFile("IMG_1.jpg", out.getvalue())
    sent = client_of(person()).post(f"{V1}/uploads/", {"file": file}, format="multipart")
    assert sent.json()["upload"]["width"] == 800


def test_a_picture_that_unpacks_into_a_giant(client_of, person):
    big = client_of(person()).post(f"{V1}/uploads/", {"file": picture((9000, 9000))}, format="multipart")
    assert code(big) == "file_too_big"


@pytest.mark.parametrize("content", [b"<svg onload=alert(1)>", b"#!/bin/sh\nrm -rf /", b"", b"II*\0tiff"])
def test_files_are_judged_by_what_is_inside(client_of, person, content):
    file = SimpleUploadedFile("photo.jpg", content, content_type="image/jpeg")
    assert client_of(person()).post(f"{V1}/uploads/", {"file": file}, format="multipart").status_code in (
        400,
        415,
    )


def test_search_folds_arabic_and_respects_blocks(client_of, person, team_of, pitch):
    me, ahmed = person("Me"), person("أحمد الشريف", name_en="Ahmed", position="gk", looking_for_team=True)
    team_of(person("كابتن"), name="صقور البرقة")
    pitch(name_ar="ملعب الواحة")
    c = client_of(me)

    def found(kind, **params):
        return len(c.get(f"{V1}/search/", params).json().get(kind, []))

    assert found("players", q="احمد") == found("players", q="AHMED") == found("players", q="الشريف احمد") == 1
    assert found("players", q="سالم") == 0
    assert found("teams", q="البرقه") == 1 and found("venues", q="واحه", scope="venues") == 1
    assert found("players", position="gk", looking="true") == 1 and found("players", position="def") == 0
    assert found("venues", max_price=100, scope="venues") == 0
    c.put(f"{V1}/people/{ahmed.id}/block/")
    assert found("players", q="احمد") == 0
