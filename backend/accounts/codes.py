"""One-time codes: sending, checking and running out."""

import hmac
import secrets
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.utils import timezone

from accounts.models import CodeChallenge, CodePurpose, User
from accounts.sms import send_sms
from core.errors import ApiError
from core.ids import uuid7

LIFE = timedelta(minutes=5)
RESEND_AFTER = timedelta(seconds=30)
MAX_WRONG = 3
MAX_SENDS = 4
MAX_PER_PHONE = 6  # challenges for one phone in an hour


def _fingerprint(challenge_id, code: str) -> str:
    return hmac.new(settings.SECRET_KEY.encode(), f"{challenge_id}:{code}".encode(), "sha256").hexdigest()


def _new_code() -> str:
    return settings.OTP_FIXED_CODE or f"{secrets.randbelow(1_000_000):06d}"


def _deliver(challenge: CodeChallenge, code: str) -> None:
    text = f"رمز أجدابيا بلاي: {code}\nلا تشاركه مع أحد."
    transaction.on_commit(lambda: send_sms(challenge.phone, text))


def start(purpose: CodePurpose, phone: str, *, user: User | None = None, form: dict | None = None):
    """Makes a challenge and sends its code. Without a phone (a reset for an
    account that does not exist) nothing is sent, but the answer looks the same."""
    now = timezone.now()
    if phone:
        recent = CodeChallenge.objects.filter(phone=phone, created_at__gt=now - timedelta(hours=1)).count()
        if recent >= MAX_PER_PHONE:
            raise ApiError("too_many_codes", "Too many codes for this number.", 429, retry_after=3600)
    code, challenge_id = _new_code(), uuid7()
    challenge = CodeChallenge.objects.create(
        id=challenge_id,
        purpose=purpose,
        phone=phone,
        user=user,
        form=form or {},
        code_hash=_fingerprint(challenge_id, code),
        expires_at=now + LIFE,
    )
    if phone:
        _deliver(challenge, code)
    return challenge


def resend(challenge_id) -> CodeChallenge:
    with transaction.atomic():
        challenge = _open(challenge_id)
        now = timezone.now()
        since = now - challenge.sent_at
        if since < RESEND_AFTER:
            wait = int((RESEND_AFTER - since).total_seconds()) + 1
            raise ApiError("resend_too_soon", "Wait before asking again.", 429, retry_after=wait)
        if challenge.times_sent >= MAX_SENDS:
            raise ApiError("too_many_attempts", "Start again.", 429)
        code = _new_code()
        challenge.code_hash = _fingerprint(challenge.id, code)
        challenge.sent_at, challenge.expires_at = now, now + LIFE
        challenge.wrong_tries = 0
        challenge.times_sent += 1
        challenge.save()
        if challenge.phone:
            _deliver(challenge, code)
        return challenge


def _open(challenge_id) -> CodeChallenge:
    challenge = CodeChallenge.objects.select_for_update().filter(id=challenge_id, used_at=None).first()
    if not challenge or challenge.expires_at <= timezone.now():
        raise ApiError("code_expired", "This code ran out. Ask for a new one.")
    return challenge


def check(challenge_id, code: str, purpose: CodePurpose, *, use: bool) -> CodeChallenge:
    """Returns the challenge if the code is right. Every wrong code is counted,
    also when the answer is an error."""
    problem = None
    with transaction.atomic():
        challenge = _open(challenge_id)
        if challenge.purpose != purpose:
            raise ApiError("code_expired", "This code is for something else.")
        if challenge.wrong_tries >= MAX_WRONG:
            raise ApiError("too_many_attempts", "Too many wrong codes. Ask for a new one.", 429)
        right = hmac.compare_digest(challenge.code_hash, _fingerprint(challenge.id, code.strip()))
        if purpose == CodePurpose.RESET and challenge.user_id is None:
            right = False  # nobody was sent this code
        if right:
            if use:
                challenge.used_at = timezone.now()
                challenge.save(update_fields=["used_at"])
            return challenge
        challenge.wrong_tries += 1
        challenge.save(update_fields=["wrong_tries"])
        problem = "too_many_attempts" if challenge.wrong_tries >= MAX_WRONG else "wrong_code"
    raise ApiError(problem, "The code is wrong.", 429 if problem == "too_many_attempts" else 400)
