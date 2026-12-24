"""Alerts for closed phones: what is sent to Google, without asking Google."""

import json

import pytest

jwt = pytest.importorskip("jwt", reason="comes with requirements-live.txt")
requests = pytest.importorskip("requests")

from accounts import tokens  # noqa: E402
from accounts.models import AuthSession  # noqa: E402
from notifications import push  # noqa: E402

pytestmark = pytest.mark.django_db


class Answer:
    def __init__(self, status=200, body=None):
        self.status_code, self._body, self.ok, self.text = status, body or {}, status < 400, ""

    def json(self):
        return self._body

    def raise_for_status(self):
        assert self.ok


@pytest.fixture
def google(tmp_path, settings, monkeypatch):
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import rsa

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    pem = key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()
    )
    account = {
        "client_email": "robot@example.test",
        "token_uri": "https://token.test",
        "project_id": "ajdabiya-play",
        "private_key": pem.decode(),
    }
    (tmp_path / "firebase.json").write_text(json.dumps(account))
    settings.FCM_CREDENTIALS_FILE = str(tmp_path / "firebase.json")
    monkeypatch.setitem(push._token, "until", 0.0)
    sent = []

    def post(url, data=None, json=None, headers=None, timeout=None):
        if url == "https://token.test":
            claim = jwt.decode(
                data["assertion"], key.public_key(), algorithms=["RS256"], audience="https://token.test"
            )
            assert claim["iss"] == "robot@example.test"
            return Answer(body={"access_token": "short-lived", "expires_in": 3600})
        assert headers == {"Authorization": "Bearer short-lived"} and url.endswith(
            "ajdabiya-play/messages:send"
        )
        sent.append(json["message"])
        return Answer(404 if json["message"]["token"] == "removed" else 200)

    monkeypatch.setattr(requests, "post", post)
    return sent


def test_an_alert_reaches_every_phone_and_forgets_removed_ones(google, person):
    user = person()
    for name in ("phone-1", "removed"):
        tokens.open_session(user)
        AuthSession.objects.filter(user=user, push_token="").update(push_token=name)
    known = list(AuthSession.objects.filter(user=user).values_list("push_token", flat=True))
    push._deliver(known, "حجز جديد", {"ref_type": "booking", "ref": 7})
    assert {m["token"] for m in google} == {"phone-1", "removed"}
    assert google[0]["notification"]["body"] == "حجز جديد" and google[0]["data"]["ref"] == "7"
    left = set(AuthSession.objects.filter(user=user).values_list("push_token", flat=True))
    assert left == {"phone-1", ""}
