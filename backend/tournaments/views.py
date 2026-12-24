from datetime import timedelta

from django.db.models import Q
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import IsAuthenticatedOrReadOnly

from bookings.hours import today
from core.bundle import Bundle
from core.errors import not_found
from core.forms import read
from core.throttles import UserBurst, WriteRate
from tournaments import service
from tournaments.models import TournamentState
from tournaments.present import present_tournament, tournament_rows


class TournamentIn(serializers.Serializer):
    name = serializers.CharField(min_length=3, max_length=40)
    max_teams = serializers.IntegerField(min_value=3, max_value=16)
    fee = serializers.IntegerField(min_value=0, max_value=2000)
    prize = serializers.IntegerField(min_value=0, max_value=50000)
    first_day = serializers.DateField()
    about = serializers.CharField(max_length=400, allow_blank=True, default="")
    venue_id = serializers.UUIDField(required=False, allow_null=True)


def _answer(request, tournament_id, status=200):
    row = tournament_rows().filter(id=tournament_id).first()
    if row is None:
        raise not_found("tournament")
    bundle = Bundle(request)
    return bundle.answer(status, tournament=present_tournament(row, bundle))


@extend_schema(methods=["POST"], request=TournamentIn)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticatedOrReadOnly])
@throttle_classes([UserBurst, WriteRate])
def tournaments(request):
    """Tournaments that are open, running or ended in the last six months, or a
    new one.

    If the fees cannot cover the prize, the difference is taken from the
    organiser's wallet as a deposit."""
    if request.method == "POST":
        return _answer(request, service.create(request.user, read(request, TournamentIn)).id, 201)
    recent = Q(state=TournamentState.FINISHED, last_day__gte=today() - timedelta(days=180))
    rows = tournament_rows().filter(
        Q(state__in=[TournamentState.REGISTRATION, TournamentState.ONGOING]) | recent
    )
    bundle = Bundle(request)
    return bundle.answer(tournaments=[present_tournament(t, bundle) for t in rows[:100]])


@api_view(["GET", "DELETE"])
@permission_classes([IsAuthenticatedOrReadOnly])
def tournament(request, tournament_id):
    """One tournament. Before it starts, its organiser can call it off."""
    if request.method == "DELETE":
        service.call_off(tournament_id, request.user)
    return _answer(request, tournament_id)


@api_view(["PUT", "DELETE"])
def entry(request, tournament_id):
    """Signs the team I lead up (the fee is taken from my wallet), or pulls it
    out before the start (the fee comes back)."""
    (service.enter if request.method == "PUT" else service.pull_out)(tournament_id, request.user)
    return _answer(request, tournament_id)


@api_view(["POST"])
def start(request, tournament_id):
    """Starts a tournament of mine before every place is taken."""
    service.start_now(tournament_id, request.user)
    return _answer(request, tournament_id)


class ScorerIn(serializers.Serializer):
    player_id = serializers.UUIDField()
    count = serializers.IntegerField(min_value=1, max_value=30)


class ScoreIn(serializers.Serializer):
    score_a = serializers.IntegerField(min_value=0, max_value=99)
    score_b = serializers.IntegerField(min_value=0, max_value=99)
    scorers = ScorerIn(many=True, required=False)


@extend_schema(request=ScoreIn)
@api_view(["PUT"])
def score(request, tournament_id, fixture_id):
    """Enters or corrects a score in a tournament of mine."""
    service.record(tournament_id, fixture_id, request.user, read(request, ScoreIn))
    return _answer(request, tournament_id)
