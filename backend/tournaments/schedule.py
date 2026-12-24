"""Pure calculations of a league: who plays whom, and the table."""

from dataclasses import dataclass


def round_robin(teams: list) -> list[list[tuple]]:
    """Everyone meets everyone once (the circle method). With an odd number of
    teams one rests in each round. The app holds the same algorithm."""
    ring = [*teams, None] if len(teams) % 2 else [*teams]
    count, rounds = len(ring), []
    for number in range(count - 1):
        pairs = [(ring[i], ring[count - 1 - i]) for i in range(count // 2)]
        rounds.append(
            [(a, b) if number % 2 == 0 else (b, a) for a, b in pairs if a is not None and b is not None]
        )
        ring.insert(1, ring.pop())
    return rounds


@dataclass
class Row:
    team: object
    played: int = 0
    won: int = 0
    drawn: int = 0
    lost: int = 0
    scored: int = 0
    conceded: int = 0

    @property
    def points(self) -> int:
        return self.won * 3 + self.drawn

    def add(self, scored: int, conceded: int) -> None:
        self.played += 1
        self.scored += scored
        self.conceded += conceded
        if scored > conceded:
            self.won += 1
        elif scored < conceded:
            self.lost += 1
        else:
            self.drawn += 1


def table(teams: list, results: list[tuple]) -> list[Row]:
    """`results` holds (team a, team b, score a, score b). Order: points, goal
    difference, goals scored, then who signed up first."""
    rows = {team: Row(team) for team in teams}
    for a, b, score_a, score_b in results:
        rows[a].add(score_a, score_b)
        rows[b].add(score_b, score_a)
    order = {team: i for i, team in enumerate(teams)}
    return sorted(rows.values(), key=lambda r: (-r.points, r.conceded - r.scored, -r.scored, order[r.team]))
