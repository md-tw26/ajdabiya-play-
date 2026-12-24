"""The live connection (`/ws/`).

The app connects, says who it is with its first message, and then listens:

    app → {"type": "hello", "access": "…"}      server → {"type": "ready"}
    app → {"type": "ping"}                      every 30 seconds
    app → {"type": "typing", "thread_id": "…", "on": true}

The access key travels inside the connection, not in the address, so it is not
written in server logs.
"""

import asyncio

from channels.db import database_sync_to_async
from channels.generic.websocket import AsyncJsonWebsocketConsumer

from realtime import presence
from realtime.live import EVERYONE

HELLO_WITHIN = 10  # seconds
SAY_HELLO, SIGNED_OUT = 4401, 4403


class LiveConsumer(AsyncJsonWebsocketConsumer):
    user = None
    session = None
    _deadline = None

    async def connect(self):
        await self.accept()
        self._deadline = asyncio.create_task(self._hang_up_without_hello())

    async def _hang_up_without_hello(self):
        await asyncio.sleep(HELLO_WITHIN)
        await self.close(SAY_HELLO)

    async def disconnect(self, code):
        if self._deadline:
            self._deadline.cancel()
        await self.channel_layer.group_discard(EVERYONE, self.channel_name)
        if self.user:
            await self.channel_layer.group_discard(f"user.{self.user.id}", self.channel_name)
            await self.channel_layer.group_discard(f"session.{self.session.id}", self.channel_name)
            if await asyncio.to_thread(presence.left, self.user.id):
                await self._tell_contacts(online=False)

    async def receive_json(self, content, **kwargs):
        kind = content.get("type") if isinstance(content, dict) else None
        if kind == "hello" and self.user is None:
            await self._hello(content.get("access"))
        elif kind == "ping":
            if self.user:
                await asyncio.to_thread(presence.still_here, self.user.id)
            await self.send_json({"type": "pong"})
        elif kind == "typing" and self.user:
            await self._typing(content)

    async def _hello(self, access):
        self._deadline.cancel()
        if access:
            self.session = await database_sync_to_async(self._find_session)(str(access))
            if self.session is None:
                await self.close(SAY_HELLO)
                return
            self.user = self.session.user
            await self.channel_layer.group_add(f"user.{self.user.id}", self.channel_name)
            await self.channel_layer.group_add(f"session.{self.session.id}", self.channel_name)
            if await asyncio.to_thread(presence.arrived, self.user.id):
                await self._tell_contacts(online=True)
        await self.channel_layer.group_add(EVERYONE, self.channel_name)
        await self.send_json({"type": "ready", "guest": self.user is None})

    @staticmethod
    def _find_session(access):
        from accounts.tokens import session_for

        return session_for(access)

    async def _typing(self, content):
        from chat.people import others_in

        others = await database_sync_to_async(others_in)(content.get("thread_id"), self.user.id)
        event = {
            "type": "typing",
            "thread_id": str(content.get("thread_id")),
            "user_id": str(self.user.id),
            "on": bool(content.get("on")),
        }
        for user_id in others:
            await self.channel_layer.group_send(f"user.{user_id}", {"type": "deliver", "event": event})

    async def _tell_contacts(self, *, online):
        from chat.people import contacts_of

        contacts = await database_sync_to_async(contacts_of)(self.user.id)
        event = {"type": "presence", "user_id": str(self.user.id), "online": online}
        for user_id in contacts:
            await self.channel_layer.group_send(f"user.{user_id}", {"type": "deliver", "event": event})

    async def deliver(self, message):
        """Anything the rules sent to this person's group."""
        await self.send_json(message["event"])
        if message["event"].get("type") == "signed_out":
            await self.close(SIGNED_OUT)
