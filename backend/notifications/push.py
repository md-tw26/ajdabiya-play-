"""Push alerts through Firebase Cloud Messaging.

Off until FCM_CREDENTIALS_FILE points at the service-account file of your own
Firebase project (Project settings → Service accounts → Generate key).
"""

import json
import logging
import threading
import time

from django.conf import settings

from accounts.models import AuthSession

log = logging.getLogger(__name__)
_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
_token = {"value": "", "until": 0.0}
_lock = threading.Lock()


def enabled() -> bool:
    return bool(settings.FCM_CREDENTIALS_FILE)


def _access_token(account: dict) -> str:
    """Google's OAuth2 "service account" exchange: sign a short claim, get a key."""
    import jwt
    import requests

    with _lock:
        if _token["until"] > time.time() + 60:
            return _token["value"]
        now = int(time.time())
        claim = {
            "iss": account["client_email"],
            "scope": _SCOPE,
            "aud": account["token_uri"],
            "iat": now,
            "exp": now + 3600,
        }
        signed = jwt.encode(claim, account["private_key"], algorithm="RS256")
        grant = "urn:ietf:params:oauth:grant-type:jwt-bearer"
        answer = requests.post(
            account["token_uri"], data={"grant_type": grant, "assertion": signed}, timeout=10
        )
        answer.raise_for_status()
        body = answer.json()
        _token.update(value=body["access_token"], until=now + body["expires_in"])
        return _token["value"]


def send(user, text: str, data: dict) -> None:
    """Sends to every device of `user`, in the background so nobody waits."""
    sessions = AuthSession.objects.filter(user=user, revoked_at__isnull=True).exclude(push_token="")
    tokens = list(sessions.values_list("push_token", flat=True))
    if tokens:
        threading.Thread(target=_deliver, args=(tokens, text, data), daemon=True).start()


def _deliver(tokens: list[str], text: str, data: dict) -> None:
    import requests

    try:
        with open(settings.FCM_CREDENTIALS_FILE, encoding="utf-8") as file:
            account = json.load(file)
        headers = {"Authorization": f"Bearer {_access_token(account)}"}
        url = f"https://fcm.googleapis.com/v1/projects/{account['project_id']}/messages:send"
        for token in tokens:
            message = {
                "token": token,
                "notification": {"title": "AjdabiyaPlay", "body": text},
                "data": {k: str(v) for k, v in data.items()},
            }
            answer = requests.post(url, headers=headers, json={"message": message}, timeout=10)
            if answer.status_code == 404:  # the app was removed from that phone
                AuthSession.objects.filter(push_token=token).update(push_token="")
            elif not answer.ok:
                log.warning("push alert refused: %s %s", answer.status_code, answer.text[:200])
    except Exception:
        log.exception("push alerts were not sent")
