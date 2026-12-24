from core.bundle import Bundle, bi, place
from teams.models import Team, TeamRequest, TeamRole


def present_team(t: Team, bundle: Bundle, *, with_players: bool = False) -> dict:
    """A team with its squad. In lists only the captain's profile comes along;
    the team's own page brings everyone's."""
    members = list(t.members.all())
    for m in members:
        if with_players or m.role == TeamRole.CAPTAIN:
            bundle.user(m.user_id)
    return {
        "id": str(t.id),
        "name": bi(t.name_ar, t.name_en),
        "short_name": t.short_name,
        "color": t.color,
        "crest": bundle.file(t.crest),
        "cover": bundle.file(t.cover),
        "bio": t.bio,
        "city": place(t.city),
        "recruiting": t.recruiting,
        "needs": t.needs,
        "founded": t.created_at,
        "wins": t.wins,
        "draws": t.draws,
        "losses": t.losses,
        "goals_for": t.goals_for,
        "goals_against": t.goals_against,
        "closed": t.closed_at is not None,
        "members": [{"user_id": str(m.user_id), "role": m.role, "number": m.number} for m in members],
    }


def present_request(r: TeamRequest, bundle: Bundle) -> dict:
    return {
        "id": str(r.id),
        "team_id": bundle.team(r.team_id),
        "user_id": bundle.user(r.user_id),
        "invite": r.invite,
        "message": r.message,
        "state": r.state,
        "at": r.created_at,
    }
