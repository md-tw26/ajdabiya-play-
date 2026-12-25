"""Signing up and in, one's own account, and other people's profiles."""

from django.conf import settings
from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from accounts import codes, forms, profile, service, social_graph, tokens
from accounts.models import AuthSession, CodeChallenge, CodePurpose, Follow, FollowState, User
from core.bundle import Bundle
from core.errors import not_found
from core.forms import AnswerIn, read
from core.text import masked_phone
from core.throttles import AuthRate


def _ip(request) -> str | None:
    forwarded = request.META.get("HTTP_X_FORWARDED_FOR", "")
    trusted = settings.REST_FRAMEWORK["NUM_PROXIES"]
    if trusted and forwarded:
        return forwarded.split(",")[-min(trusted, forwarded.count(",") + 1)].strip()
    return request.META.get("REMOTE_ADDR") or None


def _challenge(challenge: CodeChallenge, *, show_phone: bool = True) -> dict:
    out = {
        "challenge_id": str(challenge.id),
        "phone": masked_phone(challenge.phone) if show_phone else "",
        "expires_in": int(codes.LIFE.total_seconds()),
        "resend_in": int(codes.RESEND_AFTER.total_seconds()),
    }
    if settings.OTP_FIXED_CODE and settings.TRYING:
        out["test_code"] = settings.OTP_FIXED_CODE
    return out


def own_account(user: User, request) -> dict:
    """What only the person themselves may read about their account."""
    return {
        "id": str(user.id),
        "phone": user.phone,
        "email": user.email or "",
        "profile_done": user.profile_done,
        "is_staff": user.is_staff,
        "settings": {
            name: getattr(user, name)
            for name in (
                "private_account",
                "show_online",
                "show_stats",
                "message_policy",
                "push_likes",
                "push_comments",
                "push_matches",
                "push_bookings",
                "push_news",
                "language",
            )
        },
    }


def _signed_in(request, user: User, form: dict, status: int = 200) -> Response:
    keys = tokens.open_session(user, device=form["device"], platform=form["platform"], ip=_ip(request))
    request.user = user
    bundle = Bundle(request)
    bundle.user(user.id)
    return bundle.answer(status, keys=keys, me=own_account(user, request))


# --------------------------------------------------------------- sign in ----


@extend_schema(request=forms.SignInForm)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([AuthRate])
def sign_in(request):
    """Signs in with a phone number, an email or a username.

    Five wrong passwords lock the account for a while; the wait doubles."""
    form = read(request, forms.SignInForm)
    return _signed_in(request, service.sign_in(form["identifier"], form["password"]), form)


@extend_schema(request=forms.RefreshForm)
@api_view(["POST"])
@permission_classes([AllowAny])
def refresh(request):
    """Trades the refresh key for a new pair of keys."""
    return Response({"keys": tokens.refresh(read(request, forms.RefreshForm)["refresh"])})


@api_view(["POST"])
def sign_out(request):
    """Ends the session of this device."""
    tokens.end_sessions(AuthSession.objects.filter(pk=request.auth.pk))
    return Response(status=204)


# --------------------------------------------------------------- sign up ----


@extend_schema(request=forms.SignUpForm)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([AuthRate])
def sign_up(request):
    """Checks the form and sends a code to the phone. No account exists yet."""
    form = read(request, forms.SignUpForm)
    return Response(_challenge(service.start_sign_up(**form)), status=201)


@extend_schema(request=forms.SignUpCodeForm)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([AuthRate])
def sign_up_verify(request):
    """Checks the code, creates the account and signs it in."""
    form = read(request, forms.SignUpCodeForm)
    return _signed_in(request, service.finish_sign_up(form["challenge_id"], form["code"]), form, 201)


@extend_schema(request=forms.ChallengeForm)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([AuthRate])
def resend_code(request):
    """Sends a new code, after half a minute at the earliest."""
    challenge = codes.resend(read(request, forms.ChallengeForm)["challenge_id"])
    return Response(_challenge(challenge, show_phone=challenge.purpose == CodePurpose.SIGN_UP))


@api_view(["GET"])
@permission_classes([AllowAny])
def username_available(request):
    """Whether `?username=` is free."""
    name = request.query_params.get("username", "").strip()
    me = request.user if request.user.is_authenticated else None
    return Response({"available": bool(name) and profile.username_free(name, me)})


# -------------------------------------------------------------- password ----


@extend_schema(request=forms.ResetForm)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([AuthRate])
def reset_start(request):
    """Sends a code to the account's phone, if there is such an account.

    The answer is the same either way."""
    challenge = service.start_reset(read(request, forms.ResetForm)["identifier"])
    return Response(_challenge(challenge, show_phone=False), status=201)


@extend_schema(request=forms.CodeForm)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([AuthRate])
def reset_check(request):
    """Says whether the code is right without using it up."""
    form = read(request, forms.CodeForm)
    codes.check(form["challenge_id"], form["code"], CodePurpose.RESET, use=False)
    return Response(status=204)


@extend_schema(request=forms.NewPasswordForm)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([AuthRate])
def reset_finish(request):
    """Sets the new password and signs every device out."""
    form = read(request, forms.NewPasswordForm)
    service.finish_reset(form["challenge_id"], form["code"], form["new_password"])
    return Response(status=204)


@extend_schema(request=forms.ChangePasswordForm)
@api_view(["POST"])
@throttle_classes([AuthRate])
def change_password(request):
    """Changes the password and signs the other devices out."""
    form = read(request, forms.ChangePasswordForm)
    service.change_password(request.user, request.auth, form["current"], form["new"])
    return Response(status=204)


# -------------------------------------------------------------- sessions ----


@api_view(["GET", "DELETE"])
def sessions(request):
    """The devices I am signed in on. DELETE ends all but this one."""
    mine = AuthSession.objects.filter(user=request.user, revoked_at__isnull=True)
    if request.method == "DELETE":
        tokens.end_sessions(mine.exclude(pk=request.auth.pk))
        return Response(status=204)
    rows = mine.filter(refresh_expires_at__gt=timezone.now())
    return Response(
        {
            "sessions": [
                {
                    "id": str(s.id),
                    "device": s.device or "—",
                    "platform": s.platform,
                    "ip": s.ip or "",
                    "last_active": s.last_active_at,
                    "current": s.pk == request.auth.pk,
                }
                for s in rows
            ]
        }
    )


@api_view(["DELETE"])
def one_session(request, session_id):
    """Ends the session of one of my devices."""
    tokens.end_sessions(AuthSession.objects.filter(user=request.user, pk=session_id))
    return Response(status=204)


@extend_schema(request=forms.PushTokenForm)
@api_view(["PUT"])
def push_token(request):
    """Remembers where this phone receives push alerts."""
    token = read(request, forms.PushTokenForm)["token"]
    if token:  # one phone, one owner
        AuthSession.objects.filter(push_token=token).exclude(pk=request.auth.pk).update(push_token="")
    AuthSession.objects.filter(pk=request.auth.pk).update(push_token=token)
    return Response(status=204)


# ------------------------------------------------------------ my account ----


@extend_schema(methods=["PATCH"], request=forms.ProfileForm)
@api_view(["GET", "PATCH"])
def me(request):
    """My account: profile, privacy and alert settings."""
    user = request.user
    if request.method == "PATCH":
        user = profile.update(user, read(request, forms.ProfileForm))
    bundle = Bundle(request)
    bundle.user(user.id)
    return bundle.answer(me=own_account(user, request))


@extend_schema(request=forms.PasswordForm)
@api_view(["POST"])
@throttle_classes([AuthRate])
def close_account(request):
    """Deletes my account and personal data. Needs the password."""
    profile.close_account(request.user, read(request, forms.PasswordForm)["password"])
    return Response(status=204)


@api_view(["GET"])
def my_people(request):
    """The ids of everyone I follow, asked to follow, or blocked."""
    links = Follow.objects.filter(follower=request.user).values_list("followed_id", "state")
    bundle = Bundle(request)
    blocked = [bundle.user(i) for i in request.user.blocks_made.values_list("blocked_id", flat=True)]
    return bundle.answer(
        following=[str(i) for i, state in links if state == FollowState.ACCEPTED],
        asked=[str(i) for i, state in links if state == FollowState.PENDING],
        blocked=blocked,
    )


# ---------------------------------------------------------- other people ----


def _person(user_id) -> User:
    user = User.objects.filter(id=user_id, deleted_at__isnull=True, is_active=True).first()
    if user is None:
        raise not_found("person")
    return user


@api_view(["GET"])
@permission_classes([AllowAny])
def person(request, user_id):
    """Someone's profile."""
    bundle = Bundle(request)
    bundle.user(_person(user_id).id)
    return bundle.answer(id=str(user_id))


@api_view(["GET"])
@permission_classes([AllowAny])
def person_by_username(request, username):
    """A profile by its @username, for mentions and shared links."""
    user = User.objects.filter(username__iexact=username, is_active=True).first()
    if user is None:
        raise not_found("person")
    bundle = Bundle(request)
    return bundle.answer(id=bundle.user(user.id))


@api_view(["GET"])
@permission_classes([AllowAny])
def followers(request, user_id):
    """Who follows this person."""
    return _people_list(request, _person(user_id).follower_links, "follower_id")


@api_view(["GET"])
@permission_classes([AllowAny])
def following(request, user_id):
    """Who this person follows."""
    return _people_list(request, _person(user_id).following_links, "followed_id")


def _people_list(request, links, column):
    viewer = request.user if request.user.is_authenticated else None
    hidden = social_graph.hidden_from(viewer)
    ids = (
        links.filter(state=FollowState.ACCEPTED, **{f"{column[:-3]}__is_active": True})
        .exclude(**{f"{column}__in": hidden})
        .order_by("-id")
        .values_list(column, flat=True)[:500]
    )
    bundle = Bundle(request)
    return bundle.answer(ids=[bundle.user(i) for i in ids])


@api_view(["PUT", "DELETE"])
def follow(request, user_id):
    """Follows (PUT) or unfollows (DELETE) someone.

    A private account gets a request first; `state` says which it was."""
    if request.method == "DELETE":
        social_graph.unfollow(request.user, user_id)
        state = "none"
    else:
        state = social_graph.follow(request.user, _person(user_id))
    bundle = Bundle(request)
    bundle.user(user_id)
    bundle.user(request.user.id)
    return bundle.answer(state=state)


@extend_schema(request=AnswerIn)
@api_view(["POST"])
def answer_follow(request, link_id):
    """Accepts or declines someone who asked to follow me."""
    accept = read(request, AnswerIn)["accept"]
    social_graph.answer_follow(request.user, link_id, accept=accept)
    return Response(status=204)


@api_view(["PUT", "DELETE"])
def block(request, user_id):
    """Blocks (PUT) or unblocks (DELETE) someone."""
    if request.method == "DELETE":
        social_graph.unblock(request.user, user_id)
    else:
        social_graph.block(request.user, _person(user_id))
    return Response(status=204)


@api_view(["GET"])
@permission_classes([AllowAny])
def suggested(request):
    """Players worth following: same city first, then the most followed."""
    from accounts.suggest import suggest_players

    viewer = request.user if request.user.is_authenticated else None
    bundle = Bundle(request)
    return bundle.answer(ids=[bundle.user(i) for i in suggest_players(viewer)])
