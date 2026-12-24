"""Signed-in devices.

A device gets two random keys: a short-lived *access* key it shows with every
request and a long-lived *refresh* key it trades for a new pair. The database
keeps only their SHA-256 fingerprints. Ending a session works at once, because
every request looks its session up.
"""

import hashlib
import secrets
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.utils import timezone

from accounts.models import AuthSession, User
from core.errors import ApiError

# A phone that lost the answer to a refresh may ask again with the old key for
# this long. After that, an old key means someone copied it.
RETRY_WINDOW = timedelta(minutes=2)


def fingerprint(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def _new_keys(session: AuthSession) -> dict:
    access, refresh = secrets.token_urlsafe(32), secrets.token_urlsafe(48)
    now = timezone.now()
    session.access_hash = fingerprint(access)
    session.access_expires_at = now + settings.ACCESS_TOKEN_LIFE
    session.refresh_hash = fingerprint(refresh)
    session.refresh_expires_at = now + settings.REFRESH_TOKEN_LIFE
    session.refreshed_at = session.last_active_at = now
    return {
        "access": access,
        "refresh": refresh,
        "expires_in": int(settings.ACCESS_TOKEN_LIFE.total_seconds()),
        "session_id": str(session.id),
    }


def open_session(user: User, *, device: str = "", platform: str = "", ip: str | None = None) -> dict:
    session = AuthSession(user=user, device=device[:80], platform=platform[:20], ip=ip)
    keys = _new_keys(session)
    session.save()
    return keys


def refresh(token: str) -> dict:
    """Trades a refresh key for a new pair. Each key works once."""
    mark = fingerprint(token)
    ended = ApiError("session_ended", "Sign in again.", 401)
    with transaction.atomic():
        now = timezone.now()
        alive = AuthSession.objects.select_for_update().filter(
            revoked_at__isnull=True, refresh_expires_at__gt=now, user__is_active=True
        )
        session = alive.filter(refresh_hash=mark).first()
        if session:
            session.previous_refresh_hash = mark
            keys = _new_keys(session)
            session.save()
            return keys
        reused = alive.filter(previous_refresh_hash=mark).first()
        if not reused:
            raise ended
        if now - reused.refreshed_at <= RETRY_WINDOW:
            keys = _new_keys(reused)
            reused.save()
            return keys
        reused.revoked_at = now
        reused.save(update_fields=["revoked_at"])
    raise ended  # outside the transaction, so the session stays ended


def session_for(access: str) -> AuthSession | None:
    now = timezone.now()
    session = (
        AuthSession.objects.select_related("user")
        .filter(access_hash=fingerprint(access), revoked_at__isnull=True)
        .first()
    )
    if not session or session.access_expires_at <= now or not session.user.is_active:
        return None
    if now - session.last_active_at > timedelta(minutes=1):
        AuthSession.objects.filter(pk=session.pk).update(last_active_at=now)
        User.objects.filter(pk=session.user_id).update(last_seen_at=now)
    return session


def end_sessions(sessions) -> None:
    """Signs devices out and tells any of them that is connected right now."""
    from realtime import live

    ids = list(sessions.filter(revoked_at__isnull=True).values_list("id", flat=True))
    AuthSession.objects.filter(id__in=ids).update(revoked_at=timezone.now(), push_token="")
    for session_id in ids:
        live.to_group(f"session.{session_id}", {"type": "signed_out"})
