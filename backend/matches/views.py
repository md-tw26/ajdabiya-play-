from datetime import timedelta

from django.db.models import Q
from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny, IsAuthenticatedOrReadOnly
from rest_framework.response import Response

from accounts.models import Level
from core.bundle import Bundle
from core.errors import not_found
from core.forms import AnswerIn, read
from core.throttles import UserBurst, WriteRate
from matches import challenges, service
from matches.models import Challenge, Match, MatchState
from matches.present import match_rows, present_challenge, present_match


class MatchIn(serializers.Serializer):
    kind = serializers.ChoiceField(service.KINDS_TO_CREATE)
    booking_id = serializers.UUIDField(required=False, allow_null=True)
    venue_id = serializers.UUIDField(required=False, allow_null=True)
    start = serializers.DateTimeField(required=False)
    minutes = serializers.ChoiceField([60, 90, 120], required=False)
    players_needed = serializers.IntegerField(min_value=4, max_value=22)
    level = serializers.ChoiceField(Level, default=Level.INTERMEDIATE)
    note = serializers.CharField(max_length=140, allow_blank=True, default="")


@extend_schema(methods=["POST"], request=MatchIn)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticatedOrReadOnly])
@throttle_classes([UserBurst, WriteRate])
def matches(request):
    """Coming matches and mine (coming and past), or a new match."""
    bundle = Bundle(request)
    if request.method == "POST":
        made = service.create(request.user, read(request, MatchIn))
        return bundle.answer(201, match=present_match(match_rows().get(pk=made.pk), bundle))
    now = timezone.now()
    coming = Q(start__gt=now - timedelta(hours=3), state__in=[MatchState.OPEN, MatchState.CONFIRMED])
    rows = list(match_rows().filter(coming).order_by("start")[:200])
    if request.user.is_authenticated:
        me = request.user
        own = Q(created_by=me) | Q(players__user=me)
        team = getattr(me, "membership", None)
        if team:
            own |= Q(team_a=team.team_id) | Q(team_b=team.team_id)
        seen = {m.pk for m in rows}
        rows += list(match_rows().filter(own).exclude(pk__in=seen).distinct().order_by("-start")[:120])
    return bundle.answer(matches=[present_match(m, bundle) for m in rows])


def _answer(request, match_id):
    row = match_rows().filter(id=match_id).first()
    if row is None:
        raise not_found("match")
    bundle = Bundle(request)
    return bundle.answer(match=present_match(row, bundle))


@api_view(["GET"])
@permission_classes([AllowAny])
def match(request, match_id):
    """One match."""
    return _answer(request, match_id)


@api_view(["GET"])
@permission_classes([AllowAny])
def of_team(request, team_id):
    """Every match a team plays or played, newest first."""
    rows = match_rows().filter(Q(team_a=team_id) | Q(team_b=team_id)).order_by("-start")[:100]
    bundle = Bundle(request)
    return bundle.answer(matches=[present_match(m, bundle) for m in rows])


@api_view(["GET"])
@permission_classes([AllowAny])
def of_person(request, user_id):
    """The matches a person played, newest first. Hidden with their statistics."""
    from accounts.models import User

    person = User.objects.filter(id=user_id, is_active=True).first()
    if person is None:
        raise not_found("person")
    bundle = Bundle(request)
    if not person.show_stats and request.user != person:
        return bundle.answer(matches=[], hidden=True)
    rows = (
        match_rows().filter(players__user=person, result_confirmed_at__isnull=False).order_by("-start")[:50]
    )
    return bundle.answer(matches=[present_match(m, bundle) for m in rows])


@api_view(["PUT", "DELETE"])
@throttle_classes([UserBurst, WriteRate])
def place(request, match_id):
    """Takes a place in a match (PUT) or gives it up (DELETE)."""
    (service.join if request.method == "PUT" else service.leave)(match_id, request.user)
    return _answer(request, match_id)


@api_view(["POST"])
def cancel(request, match_id):
    """Calls a match off, and gives its pitch back."""
    service.cancel(match_id, request.user)
    return _answer(request, match_id)


class LineIn(serializers.Serializer):
    user_id = serializers.UUIDField()
    goals = serializers.IntegerField(min_value=0, max_value=30, default=0)
    assists = serializers.IntegerField(min_value=0, max_value=30, default=0)


class ResultIn(serializers.Serializer):
    score_a = serializers.IntegerField(min_value=0, max_value=99)
    score_b = serializers.IntegerField(min_value=0, max_value=99)
    players = LineIn(many=True, required=False)
    mvp_id = serializers.UUIDField(required=False, allow_null=True)


@extend_schema(request=ResultIn)
@api_view(["POST"])
def result(request, match_id):
    """Enters the score, who scored, and the player of the match.

    It counts once the other side confirms it, or after a day of silence."""
    service.enter_result(match_id, request.user, read(request, ResultIn))
    return _answer(request, match_id)


@extend_schema(request=AnswerIn)
@api_view(["POST"])
def answer_result(request, match_id):
    """Confirms the score the other side entered, or objects to it."""
    act = service.confirm_result if read(request, AnswerIn)["accept"] else service.dispute_result
    act(match_id, request.user)
    return _answer(request, match_id)


class MarkIn(serializers.Serializer):
    user_id = serializers.UUIDField()
    score = serializers.IntegerField(min_value=1, max_value=10)


class MarksIn(serializers.Serializer):
    marks = MarkIn(many=True, allow_empty=False)


@extend_schema(methods=["POST"], request=MarksIn)
@api_view(["GET", "POST"])
def ratings(request, match_id):
    """The marks I gave the players of a match, or new ones (1 to 10)."""
    if request.method == "POST":
        service.rate(match_id, request.user, read(request, MarksIn)["marks"])
    row = Match.objects.filter(id=match_id).first()
    if row is None:
        raise not_found("match")
    given = row.ratings.filter(rater=request.user).values_list("player_id", "score")
    return Response({"marks": {str(player): score for player, score in given}})


# ------------------------------------------------------------ challenges ----


class ChallengeIn(serializers.Serializer):
    to_team_id = serializers.UUIDField()
    at = serializers.DateTimeField()
    venue_id = serializers.UUIDField(required=False, allow_null=True)
    message = serializers.CharField(max_length=200, allow_blank=True, default="")


@extend_schema(methods=["POST"], request=ChallengeIn)
@api_view(["GET", "POST"])
@throttle_classes([UserBurst, WriteRate])
def challenge_list(request):
    """My team's challenges, sent and received, or a new one."""
    bundle = Bundle(request)
    if request.method == "POST":
        made = challenges.send(request.user, **read(request, ChallengeIn))
        return bundle.answer(201, challenge=present_challenge(made, bundle))
    membership = getattr(request.user, "membership", None)
    if membership is None:
        return bundle.answer(challenges=[])
    ours = Q(from_team=membership.team_id) | Q(to_team=membership.team_id)
    rows = Challenge.objects.filter(ours).order_by("-id")[:100]
    return bundle.answer(challenges=[present_challenge(c, bundle) for c in rows])


@extend_schema(request=AnswerIn)
@api_view(["POST"])
def answer_challenge(request, challenge_id):
    """Accepts a challenge, which makes the match, or declines it."""
    row = challenges.answer(request.user, challenge_id, accept=read(request, AnswerIn)["accept"])
    bundle = Bundle(request)
    found = match_rows().filter(id=row.match_id).first()
    return bundle.answer(
        challenge=present_challenge(row, bundle), match=present_match(found, bundle) if found else None
    )


class CounterIn(serializers.Serializer):
    at = serializers.DateTimeField()


@extend_schema(request=CounterIn)
@api_view(["POST"])
def counter_challenge(request, challenge_id):
    """Answers a challenge with another time."""
    made = challenges.counter(request.user, challenge_id, read(request, CounterIn)["at"])
    bundle = Bundle(request)
    return bundle.answer(201, challenge=present_challenge(made, bundle))


@api_view(["DELETE"])
def challenge(request, challenge_id):
    """Takes back a challenge my team sent."""
    challenges.withdraw(request.user, challenge_id)
    return Response(status=204)
