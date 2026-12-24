"""One search box for people, teams, pitches, tournaments, posts and tags."""

from functools import reduce

from django.db.models import Case, IntegerField, Q, Value, When
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny

from accounts.models import Position, Role, User
from accounts.social_graph import hidden_from
from core.bundle import Bundle
from core.forms import query
from core.text import normalize
from social.feed import present_posts, tags, visible_posts
from teams.models import Team
from teams.present import present_team
from tournaments.models import TournamentState
from tournaments.present import present_tournament, tournament_rows
from venues.models import VenueState, VenueType
from venues.present import present_venue, venue_rows

SCOPES = ("all", "players", "teams", "venues", "posts", "tournaments")


class SearchIn(serializers.Serializer):
    q = serializers.CharField(max_length=80, allow_blank=True, default="")
    scope = serializers.ChoiceField(SCOPES, default="all")
    position = serializers.ChoiceField(Position, required=False)
    looking = serializers.BooleanField(default=False)
    venue_type = serializers.ChoiceField(VenueType, required=False)
    max_price = serializers.IntegerField(min_value=1, required=False)


def _matching(rows, words: list[str]):
    """Rows that hold every word, those that start with the first word on top."""
    if not words:
        return rows.annotate(best=Value(0))
    every = reduce(lambda q, w: q & Q(search_text__contains=w), words, Q())
    best = Case(
        When(search_text__startswith=" ".join(words), then=0),
        When(search_text__startswith=words[0], then=1),
        When(search_text__contains=f" {words[0]}", then=2),
        default=3,
        output_field=IntegerField(),
    )
    return rows.filter(every).annotate(best=best)


@extend_schema(parameters=[SearchIn])
@api_view(["GET"])
@permission_classes([AllowAny])
def search(request):
    """Finds people, teams, pitches, posts, tournaments and hashtags.

    Arabic spelling variants are treated as the same letter."""
    ask = query(request, SearchIn)
    viewer = request.user if request.user.is_authenticated else None
    words = normalize(ask["q"].replace("#", " ").replace("@", " ")).split()[:6]
    filtered = any(ask.get(k) for k in ("position", "looking", "venue_type", "max_price"))
    bundle = Bundle(request)
    if not words and not filtered:
        return bundle.answer()
    everything = ask["scope"] == "all"
    size = 8 if everything else 40
    out: dict = {}

    def wants(scope: str) -> bool:
        return everything or ask["scope"] == scope

    about_players = ask.get("position") or ask["looking"]
    about_venues = ask.get("venue_type") or ask.get("max_price")

    if wants("players") and not (about_venues and not about_players):
        people = User.objects.filter(is_active=True, username__isnull=False).exclude(role=Role.ADMIN)
        people = people.exclude(id__in=hidden_from(viewer))
        if ask.get("position"):
            people = people.filter(position=ask["position"])
        if ask["looking"]:
            people = people.filter(looking_for_team=True)
        ids = _matching(people, words).order_by("best", "name").values_list("id", flat=True)[:size]
        out["players"] = [bundle.user(i) for i in ids]
    if wants("venues") and not (about_players and not about_venues):
        pitches = venue_rows(viewer).filter(state=VenueState.ACTIVE)
        if ask.get("venue_type"):
            pitches = pitches.filter(kind=ask["venue_type"])
        if ask.get("max_price"):
            pitches = pitches.filter(price_per_hour__lte=ask["max_price"])
        found = _matching(pitches, words).order_by("best", "name_ar")[:size]
        out["venues"] = [present_venue(v, bundle) for v in found]
    if not filtered:
        if wants("teams"):
            rows = Team.objects.filter(closed_at=None).select_related("city", "crest", "cover")
            found = _matching(rows, words).order_by("best", "-wins").prefetch_related("members")[:size]
            out["teams"] = [present_team(t, bundle) for t in found]
        if wants("tournaments"):
            rows = tournament_rows().exclude(state=TournamentState.CANCELLED)
            found = _matching(rows, words).order_by("best", "-first_day")[:size]
            out["tournaments"] = [present_tournament(t, bundle) for t in found]
        if wants("posts"):
            found = list(_matching(visible_posts(viewer), words).order_by("-id")[:size])
            out["posts"] = present_posts(found, bundle)
            out["tags"] = tags(holding=words[0], most=5)
    return bundle.answer(**out)
