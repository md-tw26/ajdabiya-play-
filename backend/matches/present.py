from django.db.models import Prefetch

from core.bundle import Bundle
from matches.models import Challenge, Match, MatchPlayer
from matches.service import confirmers


def match_rows():
    return Match.objects.select_related("booking", "team_a", "team_b").prefetch_related(
        Prefetch("players", queryset=MatchPlayer.objects.order_by("joined_at", "id"))
    )


def present_match(m: Match, bundle: Bundle) -> dict:
    players = list(m.players.all())
    waiting = m.score_a is not None and m.result_confirmed_at is None
    me = bundle.viewer.id if bundle.viewer else None
    return {
        "id": str(m.id),
        "kind": m.kind,
        "start": m.start,
        "minutes": m.minutes,
        "venue_id": bundle.venue(m.venue_id),
        "created_by": bundle.user(m.created_by_id),
        "players_needed": m.players_needed,
        "cost_per_player": m.cost_per_player,
        "level": m.level,
        "note": m.note,
        "team_a_id": bundle.team(m.team_a_id),
        "team_b_id": bundle.team(m.team_b_id),
        "state": m.state,
        "score_a": m.score_a,
        "score_b": m.score_b,
        "mvp_id": bundle.user(m.mvp_id),
        "result_by": bundle.user(m.result_by_id),
        "result_confirmed": m.result_confirmed_at is not None,
        "can_confirm": waiting and me is not None and me in confirmers(m),
        "booking_id": str(m.booking_id) if m.booking_id else None,
        "players": [
            {"user_id": bundle.user(p.user_id), "side": p.side, "goals": p.goals, "assists": p.assists}
            for p in players
        ],
    }


def present_challenge(c: Challenge, bundle: Bundle) -> dict:
    return {
        "id": str(c.id),
        "from_team_id": bundle.team(c.from_team_id),
        "to_team_id": bundle.team(c.to_team_id),
        "at": c.at,
        "venue_id": bundle.venue(c.venue_id),
        "message": c.message,
        "state": c.state,
        "sent_at": c.created_at,
        "match_id": str(c.match_id) if c.match_id else None,
    }
