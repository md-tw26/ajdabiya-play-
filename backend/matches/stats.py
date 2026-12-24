"""A player's numbers, always worked out again from the confirmed results
rather than added to. A corrected score can therefore never leave a wrong total
behind."""

from collections import Counter

from django.db.models import Avg, Sum
from django.utils import timezone

from accounts.models import PlayerStats, Position, User
from matches.models import Match, MatchPlayer, PlayerRating, Side
from tournaments.models import FixtureGoals


def _outcome(match: Match, side: str) -> str | None:
    if not side:
        return None
    ours, theirs = (match.score_a, match.score_b) if side == Side.A else (match.score_b, match.score_a)
    return "W" if ours > theirs else "L" if ours < theirs else "D"


def _months_ago(at) -> int:
    now, then = timezone.localtime(), timezone.localtime(at)
    return (now.year - then.year) * 12 + now.month - then.month


def recompute(user_ids) -> None:
    for user in User.objects.filter(id__in=set(user_ids)):
        _recompute(user)


def _recompute(user: User) -> None:
    stats, _ = PlayerStats.objects.get_or_create(user=user)
    before = stats.earlier or {}
    played = list(
        MatchPlayer.objects.filter(user=user, match__result_confirmed_at__isnull=False)
        .select_related("match")
        .order_by("match__start")
    )
    results = [r for r in (_outcome(p.match, p.side) for p in played) if r]
    tally = Counter(results)
    cup_goals = FixtureGoals.objects.filter(player=user).select_related("fixture")
    by_month = [0] * 6
    for at, count in [(p.match.start, p.goals) for p in played] + [
        (g.fixture.at, g.count) for g in cup_goals
    ]:
        ago = _months_ago(at)
        if 0 <= ago < 6:
            by_month[5 - ago] += count
    old_months = before.get("goals_by_month") or [0] * 6

    stats.matches = before.get("matches", 0) + len(played)
    stats.goals = (
        before.get("goals", 0)
        + sum(p.goals for p in played)
        + (cup_goals.aggregate(n=Sum("count"))["n"] or 0)
    )
    stats.assists = before.get("assists", 0) + sum(p.assists for p in played)
    stats.mvp = (
        before.get("mvp", 0) + Match.objects.filter(mvp=user, result_confirmed_at__isnull=False).count()
    )
    stats.wins = before.get("wins", 0) + tally["W"]
    stats.draws = before.get("draws", 0) + tally["D"]
    stats.losses = before.get("losses", 0) + tally["L"]
    stats.clean_sheets = before.get("clean_sheets", 0)
    if user.position in (Position.GK, Position.DEF):
        stats.clean_sheets += sum(
            1 for p in played if p.side and (p.match.score_b if p.side == Side.A else p.match.score_a) == 0
        )
    marks = PlayerRating.objects.filter(player=user).aggregate(a=Avg("score"))["a"]
    stats.rating = round(marks, 2) if marks is not None else before.get("rating", 0)
    stats.form = (list(before.get("form", [])) + results)[-5:]
    stats.goals_by_month = [a + b for a, b in zip(old_months, by_month, strict=True)]
    stats.save()
