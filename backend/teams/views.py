from django.db.models import Q
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticatedOrReadOnly
from rest_framework.response import Response

from accounts.models import Position, User
from core.bundle import Bundle
from core.errors import not_found
from core.forms import AnswerIn, read
from social.models import Answer
from teams import service
from teams.models import Team, TeamMember, TeamRequest, TeamRole
from teams.present import present_request, present_team


def _rows():
    return (
        Team.objects.filter(closed_at=None)
        .select_related("city", "crest", "cover")
        .prefetch_related("members")
    )


class TeamIn(serializers.Serializer):
    name = serializers.CharField(min_length=3, max_length=24)
    short_name = serializers.CharField(min_length=1, max_length=4)
    color = serializers.IntegerField(min_value=0, max_value=0xFFFFFFFF)
    bio = serializers.CharField(max_length=200, allow_blank=True, required=False)
    recruiting = serializers.BooleanField(required=False)
    needs = serializers.ListField(child=serializers.ChoiceField(Position), required=False)
    crest_id = serializers.UUIDField(required=False, allow_null=True)
    cover_id = serializers.UUIDField(required=False, allow_null=True)


def _answer(request, team_id, status=200):
    bundle = Bundle(request)
    team = _rows().filter(id=team_id).first()
    return bundle.answer(status, team=present_team(team, bundle, with_players=True) if team else None)


@extend_schema(methods=["POST"], request=TeamIn)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticatedOrReadOnly])
def teams(request):
    """Every team, best record first, or a new one with me as captain."""
    if request.method == "POST":
        return _answer(request, service.create(request.user, read(request, TeamIn)).id, 201)
    bundle = Bundle(request)
    return bundle.answer(teams=[present_team(t, bundle) for t in _rows()[:300]])


@extend_schema(methods=["PATCH"], request=TeamIn)
@api_view(["GET", "PATCH"])
@permission_classes([IsAuthenticatedOrReadOnly])
def team(request, team_id):
    """One team with its whole squad. Its leaders can change it."""
    found = service.find(team_id)
    if request.method == "PATCH":
        service.update(found, request.user, read(request, TeamIn, partial=True))
    return _answer(request, team_id)


@api_view(["GET"])
def my_requests(request):
    """Open requests I sent, invitations I got, and requests to the team I lead."""
    mine = Q(user=request.user)
    lead = TeamMember.objects.filter(user=request.user, role__in=service.LEADERS).values("team_id")
    rows = TeamRequest.objects.filter(mine | Q(team_id__in=lead), state=Answer.PENDING, team__closed_at=None)
    bundle = Bundle(request)
    return bundle.answer(requests=[present_request(r, bundle) for r in rows])


class AskIn(serializers.Serializer):
    message = serializers.CharField(max_length=200, allow_blank=True, default="")


@extend_schema(methods=["POST"], request=AskIn)
@api_view(["POST", "DELETE"])
def ask(request, team_id):
    """Asks to join a team, or takes the request back."""
    found = service.find(team_id)
    if request.method == "DELETE":
        service.take_back(found, request.user)
        return Response(status=204)
    row = service.ask(found, request.user, read(request, AskIn)["message"])
    bundle = Bundle(request)
    return bundle.answer(201, request=present_request(row, bundle))


class InviteIn(serializers.Serializer):
    user_id = serializers.UUIDField()


@extend_schema(request=InviteIn)
@api_view(["POST"])
def invite(request, team_id):
    """Invites a player to the team I lead."""
    player = User.objects.filter(id=read(request, InviteIn)["user_id"], is_active=True).first()
    if player is None:
        raise not_found("person")
    row = service.invite(service.find(team_id), request.user, player)
    bundle = Bundle(request)
    return bundle.answer(201, request=present_request(row, bundle))


@extend_schema(request=AnswerIn)
@api_view(["POST"])
def answer(request, request_id):
    """Accepts or declines a request to my team, or an invitation to me."""
    row = service.answer(request_id, request.user, accept=read(request, AnswerIn)["accept"])
    return _answer(request, row.team_id)


@api_view(["POST"])
def leave(request, team_id):
    """Leaves my team. A captain's place passes on."""
    service.leave(service.find(team_id), request.user)
    return Response(status=204)


class RoleIn(serializers.Serializer):
    role = serializers.ChoiceField(TeamRole)


@extend_schema(methods=["PATCH"], request=RoleIn)
@api_view(["PATCH", "DELETE"])
def member(request, team_id, user_id):
    """Gives a player a role (captain only), or removes them from the team."""
    found = service.find(team_id)
    if request.method == "DELETE":
        service.remove(found, request.user, user_id)
    else:
        service.set_role(found, request.user, user_id, read(request, RoleIn)["role"])
    return _answer(request, team_id)
