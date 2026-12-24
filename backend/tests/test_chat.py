import uuid

import pytest

from accounts.models import User
from chat import service
from chat.models import Message, Participant
from tests.conftest import code
from tests.test_social import picture

pytestmark = pytest.mark.django_db
V1 = "/api/v1"


def open_with(client, other) -> str:
    return client.post(f"{V1}/threads/direct/", {"user_id": str(other.id)}).json()["thread"]["id"]


def say(client, thread, text="السلام عليكم", **more):
    return client.post(f"{V1}/threads/{thread}/messages/", {"text": text, **more}, format="json")


def inbox(client) -> list[dict]:
    return client.get(f"{V1}/threads/").json()["threads"]


@pytest.fixture
def two(client_of, person):
    """Two people who follow each other."""
    a, b = person("A"), person("B")
    client_of(a).put(f"{V1}/people/{b.id}/follow/")
    client_of(b).put(f"{V1}/people/{a.id}/follow/")
    return a, b, client_of(a), client_of(b)


def test_talking(two):
    a, b, ca, cb = two
    thread = open_with(ca, b)
    assert open_with(cb, a) == thread, "two people have one conversation"
    assert inbox(cb) == [], "an empty one is not shown"
    for i in range(3):
        assert say(ca, thread, f"رسالة {i}").status_code == 201
    row = inbox(cb)[0]
    assert (row["unread"], row["request"], row["last"]["text"]) == (3, False, "رسالة 2")
    assert inbox(ca)[0]["unread"] == 0
    cb.post(f"{V1}/threads/{thread}/read/")
    assert inbox(cb)[0]["unread"] == 0
    seen = {p["user_id"]: p["read_to"] for p in inbox(ca)[0]["people"]}
    assert seen[str(b.id)] == row["last"]["id"], "the sender sees that it was read"


def test_sending_again_after_a_lost_connection(two):
    _, b, ca, _ = two
    thread, key = open_with(ca, b), str(uuid.uuid4())
    first = say(ca, thread, "مرة", client_id=key).json()["message"]["id"]
    assert say(ca, thread, "مرة", client_id=key).json()["message"]["id"] == first
    assert Message.objects.filter(sender__name="A").count() == 1


def test_a_stranger_arrives_as_a_request(client_of, person):
    a, b = person("A"), person("B")
    ca, cb = client_of(a), client_of(b)
    thread = open_with(ca, b)
    say(ca, thread)
    assert inbox(cb)[0]["request"] is True and inbox(ca)[0]["request"] is False
    say(cb, thread, "أهلاً")
    assert inbox(cb)[0]["request"] is False, "answering accepts it"


def test_who_may_write(client_of, person):
    stranger, closed, friends = person(), person(message_policy="nobody"), person(message_policy="followers")
    c = client_of(stranger)
    for user in (closed, friends):
        assert code(say(c, open_with(c, user))) == "messages_closed"
    client_of(friends).put(f"{V1}/people/{stranger.id}/follow/")
    assert say(c, open_with(c, friends)).status_code == 201


def test_blocking_ends_the_talk(two):
    a, b, ca, cb = two
    thread = open_with(ca, b)
    say(ca, thread)
    cb.put(f"{V1}/people/{a.id}/block/")
    assert code(say(ca, thread)) == "blocked" and code(say(cb, thread)) == "blocked"


def test_nobody_reads_other_peoples_messages(two, client_of, person):
    _, b, ca, _ = two
    thread = open_with(ca, b)
    message = say(ca, thread, "سر").json()["message"]["id"]
    spy = client_of(person())
    for answer in (
        spy.get(f"{V1}/threads/{thread}/"),
        spy.get(f"{V1}/threads/{thread}/messages/"),
        say(spy, thread),
        spy.post(f"{V1}/threads/{thread}/read/"),
        spy.get(f"{V1}/messages/{message}/"),
        spy.delete(f"{V1}/messages/{message}/"),
        spy.post(f"{V1}/messages/{message}/reactions/", {"emoji": "👍"}),
    ):
        assert answer.status_code == 404


def test_deleting_and_reacting(two):
    _, b, ca, cb = two
    thread = open_with(ca, b)
    message = say(ca, thread, "خطأ").json()["message"]["id"]
    react = f"{V1}/messages/{message}/reactions/"
    assert list(cb.post(react, {"emoji": "🔥"}).json()["message"]["reactions"]) == ["🔥"]
    assert cb.post(react, {"emoji": "🔥"}).json()["message"]["reactions"] == {}
    assert cb.delete(f"{V1}/messages/{message}/").status_code == 403
    gone = ca.delete(f"{V1}/messages/{message}/").json()["message"]
    assert gone["deleted"] and gone["text"] == ""
    assert Message.objects.get(id=message).text == "", "it is really gone"
    assert inbox(cb)[0]["unread"] == 0


def test_clearing_is_mine_alone(two):
    _, b, ca, cb = two
    thread = open_with(ca, b)
    say(ca, thread, "قديم")
    assert ca.delete(f"{V1}/threads/{thread}/").status_code == 204
    assert inbox(ca) == [] and len(inbox(cb)) == 1
    say(cb, thread, "جديد")
    texts = [m["text"] for m in ca.get(f"{V1}/threads/{thread}/messages/").json()["messages"]]
    assert texts == ["جديد"] and len(cb.get(f"{V1}/threads/{thread}/messages/").json()["messages"]) == 2


def test_older_messages(two):
    _, b, ca, _ = two
    thread = open_with(ca, b)
    for i in range(45):
        say(ca, thread, str(i))
    page = ca.get(f"{V1}/threads/{thread}/messages/").json()
    assert len(page["messages"]) == 40 and page["more"] and page["messages"][0]["text"] == "44"
    rest = ca.get(f"{V1}/threads/{thread}/messages/?before={page['messages'][-1]['id']}").json()
    assert [m["text"] for m in rest["messages"]] == ["4", "3", "2", "1", "0"] and not rest["more"]


def test_a_picture_in_a_chat(two):
    _, b, ca, cb = two
    thread = open_with(ca, b)
    upload = ca.post(f"{V1}/uploads/", {"file": picture()}, format="multipart").json()["upload"]["id"]
    sent = say(ca, thread, "", kind="image", media_id=upload).json()["message"]
    assert sent["media"]["width"] == 1600
    assert say(cb, thread, "", kind="image", media_id=upload).status_code == 400, "someone else's file"
    assert say(ca, thread, "x", kind="system").status_code == 400, "nobody can fake a system line"


def test_team_chat_follows_the_team(client_of, person, team_of):
    captain, player = person("Captain"), person("Player")
    c, p = client_of(captain), client_of(player)
    team = c.post(
        f"{V1}/teams/",
        {"name": "الأهلي", "short_name": "AHL", "color": 1, "recruiting": True, "needs": []},
        format="json",
    ).json()["team"]["id"]
    request = p.post(f"{V1}/teams/{team}/ask/", {}).json()["request"]["id"]
    assert inbox(p) == []
    c.post(f"{V1}/teams/requests/{request}/", {"accept": True})
    thread = inbox(p)[0]
    assert thread["kind"] == "team" and thread["ref"] == team
    assert say(p, thread["id"], "أهلاً بالفريق").status_code == 201
    p.post(f"{V1}/teams/{team}/leave/")
    assert inbox(p) == [] and say(p, thread["id"]).status_code == 404


def test_support(client_of, person):
    c = client_of(person("Ali"))
    form = {"subject": "شحن المحفظة", "category": "wallet", "message": "لم يصل الرصيد"}
    assert c.post(f"{V1}/tickets/", form).json()["ticket"]["number"] == "T-1041"
    thread = c.post(f"{V1}/threads/support/").json()["thread"]["id"]
    say(c, thread, "هل من جديد؟")
    say(c, thread, "أنتظركم")
    team = User.objects.get(username="ajdabiyaplay")
    assert Message.objects.filter(thread=thread, sender=team).count() == 1, "one automatic answer a day"
    service.send(Participant.objects.get(thread=thread, user=team).thread, team, text="تم الحل")
    assert inbox(c)[0]["last"]["text"] == "تم الحل"


def test_the_official_name_cannot_be_taken(client_of, person):
    c = client_of(person())
    for name in ("AjdabiyaPlay", "Admin", "SUPPORT"):
        assert code(c.patch(f"{V1}/me/", {"username": name})) == "username_taken"
