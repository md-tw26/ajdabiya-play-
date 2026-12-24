"""The live connection, tested against the real ASGI application."""

import json

import pytest
from asgiref.sync import sync_to_async
from asgiref.testing import ApplicationCommunicator

from accounts import tokens
from accounts.models import AuthSession
from chat import people, service
from config.asgi import application
from realtime import live, presence

pytestmark = [pytest.mark.django_db(transaction=True), pytest.mark.asyncio]


class Socket(ApplicationCommunicator):
    """A phone's end of the connection."""

    async def connect(self):
        await self.send_input({"type": "websocket.connect"})
        assert (await self.receive_output(3))["type"] == "websocket.accept"

    async def say(self, text: str):
        await self.send_input({"type": "websocket.receive", "text": text})

    async def send_json_to(self, data):
        await self.say(json.dumps(data))

    async def receive_json_from(self, timeout=3):
        event = await self.receive_output(timeout)
        assert event["type"] == "websocket.send", event
        return json.loads(event["text"])

    async def disconnect(self):
        await self.send_input({"type": "websocket.disconnect", "code": 1000})
        await self.wait(3)


async def connect(user=None, access=None):
    if user:
        access = (await sync_to_async(tokens.open_session)(user))["access"]
    scope = {"type": "websocket", "path": "/ws/", "query_string": b"", "headers": [], "subprotocols": []}
    socket = Socket(application, scope)
    await socket.connect()
    await socket.send_json_to({"type": "hello", **({"access": access} if access else {})})
    return socket


async def ready(user=None):
    socket = await connect(user)
    assert await socket.receive_json_from() == {"type": "ready", "guest": user is None}
    return socket


async def until(socket, kind):
    """The next event of one kind; others (presence and so on) are skipped."""
    while True:
        event = await socket.receive_json_from(timeout=3)
        if event["type"] == kind:
            return event


async def test_a_message_arrives_live(person):
    a, b = await sync_to_async(person)("A"), await sync_to_async(person)("B")
    thread = await sync_to_async(people.direct_thread)(a, b)
    sa, sb = await ready(a), await ready(b)
    sent = await sync_to_async(service.send)(thread, a, text="أهلاً")
    event = await until(sb, "message")
    assert event["message_id"] == str(sent.id) and event["delivered_to"] == [str(b.id)]
    assert (await until(sa, "message"))["message_id"] == str(sent.id), "my other phone hears it too"

    row = await sync_to_async(service.membership)(thread.id, b)
    await sync_to_async(service.read)(row)
    assert (await until(sa, "receipt"))["read_to"] == str(sent.id)

    await sb.send_json_to({"type": "typing", "thread_id": str(thread.id), "on": True})
    typing = await until(sa, "typing")
    assert (typing["user_id"], typing["on"]) == (str(b.id), True)
    await sa.disconnect()
    await sb.disconnect()


async def test_a_stranger_cannot_listen_or_type(person):
    a, b, spy = [await sync_to_async(person)(n) for n in "ABS"]
    thread = await sync_to_async(people.direct_thread)(a, b)
    ss, sb = await ready(spy), await ready(b)
    await ss.send_json_to({"type": "typing", "thread_id": str(thread.id), "on": True})
    await ss.send_json_to({"type": "typing", "thread_id": "nonsense", "on": True})
    await sync_to_async(service.send)(thread, a, text="سر")
    assert (await sb.receive_json_from())["type"] == "message", "nothing came from the stranger"
    assert await ss.receive_nothing()
    await ss.disconnect()
    await sb.disconnect()


async def test_who_is_online(person):
    a, b = await sync_to_async(person)("A"), await sync_to_async(person)("B")
    await sync_to_async(people.direct_thread)(a, b)
    sa = await ready(a)
    sb, second = await ready(b), await ready(b)
    assert await until(sa, "presence") == {"type": "presence", "user_id": str(b.id), "online": True}
    await sb.disconnect()
    assert presence.online_among([b.id]) == {str(b.id)}, "still on the other phone"
    await second.disconnect()
    assert (await until(sa, "presence"))["online"] is False
    await sa.disconnect()


async def test_hiding_online(person):
    a, b = await sync_to_async(person)("A"), await sync_to_async(person)("B", show_online=False)
    await sync_to_async(people.direct_thread)(a, b)
    sa, sb = await ready(a), await ready(b)
    assert await sa.receive_nothing()
    await sa.disconnect()
    await sb.disconnect()


async def test_signing_out_from_afar_hangs_up(person):
    a = await sync_to_async(person)("A")
    socket = await ready(a)
    await sync_to_async(lambda: tokens.end_sessions(AuthSession.objects.filter(user=a)))()
    assert (await socket.receive_json_from())["type"] == "signed_out"
    assert (await socket.receive_output())["code"] == 4403


async def test_a_wrong_key_is_refused(person):
    socket = await connect(access="not-a-key")
    assert (await socket.receive_output())["code"] == 4401


async def test_guests_hear_public_changes():
    guest = await ready()
    await sync_to_async(live.changed)("availability", id="v", day="2026-01-01")
    assert await guest.receive_json_from() == {
        "type": "changed", "topic": "availability", "id": "v", "day": "2026-01-01"
    }  # fmt: skip
    await guest.send_json_to({"type": "ping"})
    assert await guest.receive_json_from() == {"type": "pong"}
    await guest.disconnect()


async def test_nothing_is_said_about_what_did_not_happen(person):
    from django.db import transaction

    a = await sync_to_async(person)("A")
    socket = await ready(a)

    def fails():
        with transaction.atomic():
            live.to_user(a.id, {"type": "changed", "topic": "wallet"})
            raise RuntimeError

    with pytest.raises(RuntimeError):
        await sync_to_async(fails)()
    assert await socket.receive_nothing()
    await socket.disconnect()


async def test_rubbish_does_not_break_the_line(person):
    socket = await ready(await sync_to_async(person)("A"))
    for text in ("[1,2]", "42", '{"type": 5}', '{"no": "type"}'):
        await socket.say(text)
    await socket.send_json_to({"type": "ping"})
    assert await socket.receive_json_from() == {"type": "pong"}
    await socket.disconnect()
