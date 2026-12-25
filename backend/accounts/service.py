"""Getting in: signing up, signing in, and recovering a password."""

from datetime import timedelta

from django.contrib.auth.hashers import check_password, make_password
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.db import transaction
from django.utils import timezone

from accounts import codes, lookup, tokens
from accounts.models import SIGN_UP_ROLES, AuthSession, CodePurpose, Role, SignInGuard, User
from core.errors import ApiError
from core.models import City
from core.text import libyan_mobile

MAX_FAILURES = 5
FIRST_LOCK = timedelta(seconds=30)
LONGEST_LOCK = timedelta(hours=1)

# Checked when no account matches, so "no such account" takes as long to
# answer as "wrong password" and the difference cannot be measured.
_NOBODY = make_password("nobody-has-this-password")


def check_new_password(password: str) -> None:
    try:
        validate_password(password)
    except ValidationError as problem:
        code = getattr(problem.error_list[0], "code", None) or "weak_password"
        raise ApiError(code, str(problem.messages[0])) from problem


# --------------------------------------------------------------- sign in ----


def sign_in(identifier: str, password: str) -> User:
    key = lookup.canonical(identifier)
    now = timezone.now()
    with transaction.atomic():
        guard, _ = SignInGuard.objects.select_for_update().get_or_create(key=key)
        if guard.locked_until and guard.locked_until > now:
            wait = int((guard.locked_until - now).total_seconds()) + 1
            raise ApiError("account_locked", "Too many wrong passwords.", 429, retry_after=wait)
        user = lookup.by_identifier(identifier)
        good = user.check_password(password) if user else check_password(password, _NOBODY) and False
        if good and user.is_active:
            guard.delete()
            return user
        if good:
            raise ApiError("account_suspended", "This account is suspended. Contact support.", 403)
        guard.failures += 1
        if guard.failures < MAX_FAILURES:
            guard.save()
            left = MAX_FAILURES - guard.failures
            answer = ApiError("invalid_credentials", "Wrong details.", 401, attempts_left=left)
        else:
            lock = min(FIRST_LOCK * 2**guard.rounds, LONGEST_LOCK)
            guard.failures, guard.rounds, guard.locked_until = 0, guard.rounds + 1, now + lock
            guard.save()
            answer = ApiError(
                "account_locked", "Too many wrong passwords.", 429, retry_after=int(lock.total_seconds())
            )
    raise answer  # after the transaction, so the count is kept


# --------------------------------------------------------------- sign up ----


def start_sign_up(*, name: str, phone: str, password: str, email: str = "", role: str = "player"):
    number = libyan_mobile(phone)
    if not number:
        raise ApiError("invalid_phone", "This is not a Libyan mobile number.")
    if role not in SIGN_UP_ROLES:
        raise ApiError("invalid_role", "This account type cannot be chosen.")
    check_new_password(password)
    email = email.strip().lower()
    if email and User.objects.filter(email__iexact=email).exists():
        raise ApiError("email_taken", "This email has an account.", 409)
    if User.objects.filter(phone=number).exists():
        raise ApiError("phone_taken", "This number has an account.", 409)
    form = {"name": name.strip(), "email": email, "role": role, "password": make_password(password)}
    return codes.start(CodePurpose.SIGN_UP, number, form=form)


@transaction.atomic
def _create_account(challenge) -> User:
    form = challenge.form
    if User.objects.filter(phone=challenge.phone).exists():
        raise ApiError("phone_taken", "This number has an account.", 409)
    if form["email"] and User.objects.filter(email__iexact=form["email"]).exists():
        raise ApiError("email_taken", "This email has an account.", 409)
    user = User(
        phone=challenge.phone,
        email=form["email"] or None,
        name=form["name"],
        name_en="" if any("\u0600" <= c <= "\u06ff" for c in form["name"]) else form["name"],
        role=form["role"],
        city=City.objects.filter(active=True).first(),
        password=form["password"],
    )
    user.save()
    from accounts.welcome import welcome
    from wallet.models import Wallet

    Wallet.objects.create(user=user)
    welcome(user)
    return user


def finish_sign_up(challenge_id, code: str) -> User:
    challenge = codes.check(challenge_id, code, CodePurpose.SIGN_UP, use=True)
    return _create_account(challenge)


# -------------------------------------------------------------- password ----


def start_reset(identifier: str):
    """The same answer whether the account exists or not, so this form cannot
    be used to find out who has an account."""
    user = lookup.by_identifier(identifier)
    if user and (user.is_staff or user.role == Role.ADMIN):
        user = None  # The team's passwords change on the admin site only.
    return codes.start(CodePurpose.RESET, user.phone if user and user.phone else "", user=user)


def finish_reset(challenge_id, code: str, new_password: str) -> None:
    check_new_password(new_password)
    challenge = codes.check(challenge_id, code, CodePurpose.RESET, use=True)
    user = challenge.user
    user.set_password(new_password)
    user.save(update_fields=["password"])
    SignInGuard.objects.filter(key__in=[k for k in (user.phone, user.email, user.username) if k]).delete()
    tokens.end_sessions(AuthSession.objects.filter(user=user))


def change_password(user: User, session: AuthSession, current: str, new: str) -> None:
    if not user.check_password(current):
        raise ApiError("wrong_password", "The current password is wrong.")
    if current == new:
        raise ApiError("same_password", "Choose a different password.")
    check_new_password(new)
    user.set_password(new)
    user.save(update_fields=["password"])
    tokens.end_sessions(AuthSession.objects.filter(user=user).exclude(pk=session.pk))
