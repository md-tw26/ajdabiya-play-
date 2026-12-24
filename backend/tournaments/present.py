from collections import Counter

from core.bundle import Bundle, bi
from tournaments.models import Tournament


def tournament_rows():
    return Tournament.objects.prefetch_related("entries", "fixtures", "fixtures__goals")


def present_tournament(t: Tournament, bundle: Bundle) -> dict:
    fixtures = list(t.fixtures.all())
    goals, team_of = Counter(), {}
    for f in fixtures:
        for g in f.goals.all():
            goals[g.player_id] += g.count
            team_of[g.player_id] = g.team_id
    ranked = sorted(goals.items(), key=lambda item: (-item[1], str(item[0])))[:20]
    return {
        "id": str(t.id),
        "name": bi(t.name_ar, t.name_en),
        "organizer_id": bundle.user(t.organizer_id),
        "state": t.state,
        "first_day": t.first_day,
        "last_day": t.last_day,
        "max_teams": t.max_teams,
        "team_ids": [bundle.team(e.team_id) for e in t.entries.all()],
        "fee": t.fee,
        "prize": t.prize,
        "about": bi(t.about_ar, t.about_en),
        "venue_id": bundle.venue(t.venue_id),
        "champion_id": bundle.team(t.champion_id),
        "fixtures": [
            {
                "id": str(f.id),
                "round": f.round,
                "team_a": str(f.team_a_id),
                "team_b": str(f.team_b_id),
                "at": f.at,
                "venue_id": str(f.venue_id) if f.venue_id else None,
                "score_a": f.score_a,
                "score_b": f.score_b,
                "scorers": [{"player_id": str(g.player_id), "count": g.count} for g in f.goals.all()],
            }
            for f in fixtures
        ],
        "scorers": [
            {"user_id": bundle.user(player), "team_id": bundle.team(team_of[player]), "goals": n}
            for player, n in ranked
        ],
    }
