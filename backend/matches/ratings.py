"""The six numbers on a player's card (0-99).

They start from the level and position the player chose and move with confirmed
results: goals raise shooting, assists raise passing, clean sheets raise
defending, and the marks teammates gave move everything a little. Nobody can
type them in.
"""

from accounts.models import Level, PlayerStats, Position, User

_START = {Level.BEGINNER: 52, Level.INTERMEDIATE: 62, Level.ADVANCED: 71, Level.PRO: 79}
#              pace shooting passing dribbling defending physical
_SHAPE = {
    Position.GK: (-6, -16, 0, -8, 10, 6),
    Position.DEF: (0, -9, 1, -3, 9, 6),
    Position.MID: (1, 0, 7, 4, 0, 1),
    Position.FWD: (6, 8, 0, 5, -14, 0),
}
NAMES = ("pace", "shooting", "passing", "dribbling", "defending", "physical")


def _rate(count: int, matches: int, best_per_match: float, points: int) -> float:
    return min(count / matches / best_per_match, 1) * points if matches else 0


def card_numbers(user: User, stats: PlayerStats | None) -> dict[str, int]:
    start, shape = _START[user.level], _SHAPE[user.position]
    grown = [0.0] * 6
    if stats and stats.matches:
        marks = max(-6.0, min(8.0, (stats.rating - 6) * 2.5)) if stats.rating else 0
        seasoned = min(stats.matches / 12, 4)
        goals = _rate(stats.goals, stats.matches, 1.2, 10)
        assists = _rate(stats.assists, stats.matches, 0.8, 9)
        clean = _rate(stats.clean_sheets, stats.matches, 0.5, 9)
        grown = [
            seasoned / 2 + marks / 2,
            goals + marks / 2,
            assists + marks / 2,
            (goals + assists) / 3 + marks / 2,
            clean + marks / 2,
            seasoned + marks / 2,
        ]
    return {
        name: int(max(30, min(94, round(start + bend + more))))
        for name, bend, more in zip(NAMES, shape, grown, strict=True)
    }
