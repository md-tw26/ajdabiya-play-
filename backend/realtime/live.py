"""Sending things to phones that are connected right now.

Rules call `to_user`, `to_users` or `to_everyone` with a small dictionary; the
app's live connection receives it as JSON. Messages leave only after the
database has saved the change they talk about, so the app never hears about
something that did not happen.
"""

import logging

from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from django.db import transaction

log = logging.getLogger(__name__)
EVERYONE = "everyone"


def _send(groups, event: dict) -> None:
    layer = get_channel_layer()
    send = async_to_sync(layer.group_send)
    for group in groups:
        try:
            send(group, {"type": "deliver", "event": event})
        except Exception:  # The saved change matters more than the live hint.
            log.exception("live message to %s was not sent", group)


def to_group(group: str, event: dict) -> None:
    transaction.on_commit(lambda: _send([group], event))


def to_user(user_id, event: dict) -> None:
    to_group(f"user.{user_id}", event)


def to_users(user_ids, event: dict) -> None:
    groups = [f"user.{i}" for i in {str(i) for i in user_ids if i}]
    if groups:
        transaction.on_commit(lambda: _send(groups, event))


def to_everyone(event: dict) -> None:
    to_group(EVERYONE, event)


def changed(topic: str, *, users=None, **about) -> None:
    """Tells apps that something they may be showing is out of date, so they
    ask for it again: `changed("matches", users=[…], id=…)`."""
    event = {"type": "changed", "topic": topic, **{k: str(v) for k, v in about.items() if v is not None}}
    if users is None:
        to_everyone(event)
    else:
        to_users(users, event)
