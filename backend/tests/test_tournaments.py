from datetime import timedelta

import pytest

from bookings.hours import today
from core import jobs
from tests.conftest import code
from tournaments.models import Tournament
from tournaments.schedule import round_robin, table
from wallet.models import LedgerEntry, Wallet

pytestmark = pytest.mark.django_db
V1 = "/api/v1"


def money(*people) -> list[int]:
    return [Wallet.objects.filter(user=p).values_list("balance", flat=True).first() or 0 for p in people]


def in_all_wallets() -> int:
    return sum(Wallet.objects.values_list("balance", flat=True))


def new_cup(client, **changes):
    form = {
        "name": "كأس أجدابيا",
        "max_teams": 3,
        "fee": 100,
        "prize": 250,
        "first_day": str(today() + timedelta(days=5)),
    }
    return client.post(f"{V1}/tournaments/", {**form, **changes})


@pytest.fixture
def cup(client_of, person, team_of):
    """A cup of three teams, all signed up and so already under way."""
    host = person("Host", money=1000)
    captains = [person(f"Cap{i}", money=100) for i in range(3)]
    teams = [team_of(c, person(f"Star{i}"), name=f"فريق {i}") for i, c in enumerate(captains)]
    cup = new_cup(client_of(host)).json()["tournament"]
    for c in captains:
        last = client_of(c).put(f"{V1}/tournaments/{cup['id']}/entry/")
        assert last.status_code == 200, last.json()
    return host, captains, teams, last.json()["tournament"]


@pytest.mark.parametrize("count", range(3, 17))
def test_everyone_meets_everyone_once(count):
    rounds = round_robin(list(range(count)))
    pairs = [frozenset(p) for r in rounds for p in r]
    assert len(pairs) == len(set(pairs)) == count * (count - 1) // 2
    for r in rounds:
        busy = [t for pair in r for t in pair]
        assert len(busy) == len(set(busy)), "nobody plays twice in a round"


def test_the_table_order():
    rows = table(["a", "b", "c"], [("a", "b", 1, 1), ("b", "c", 2, 0), ("c", "a", 0, 5)])
    assert [(r.team, r.points, r.scored - r.conceded) for r in rows] == [
        ("a", 4, 5),
        ("b", 4, 2),
        ("c", 0, -7),
    ]


def test_the_prize_is_always_covered(client_of, person):
    host = person(money=300)
    c = client_of(host)
    new_cup(c, prize=500, fee=100)  # three fees make 300, so 200 is missing
    assert money(host) == [100]
    assert code(new_cup(c, prize=1000, fee=0)) == "insufficient_funds"
    assert Tournament.objects.count() == 1
    assert code(new_cup(c, first_day=str(today()))) == "in_past"


def test_a_whole_cup_and_every_dinar_of_it(client_of, cup):
    host, captains, teams, t = cup
    assert t["state"] == "ongoing" and len(t["fixtures"]) == 3
    assert money(*captains) == [0, 0, 0], "each paid the fee"
    h, before = client_of(host), in_all_wallets()
    strong = str(teams[0].id)
    for f in t["fixtures"]:
        a_wins = f["team_a"] == strong or f["team_b"] != strong
        body = {"score_a": 2 if a_wins else 0, "score_b": 0 if a_wins else 2}
        answer = h.put(f"{V1}/tournaments/{t['id']}/fixtures/{f['id']}/", body, format="json")
        assert answer.status_code == 200, answer.json()
    done = answer.json()["tournament"]
    assert (done["state"], done["champion_id"]) == ("finished", strong)
    assert money(host, *captains) == [1050, 250, 0, 0], "250 to the champion, the 50 left to the organiser"
    assert in_all_wallets() == before + 300, "exactly the three fees came back out"
    again = h.put(f"{V1}/tournaments/{t['id']}/fixtures/{f['id']}/", body, format="json")
    assert code(again) == "closed", "the prize cannot be moved afterwards"


def test_scorers(client_of, cup, person):
    host, captains, teams, t = cup
    h, f = client_of(host), t["fixtures"][0]
    url = f"{V1}/tournaments/{t['id']}/fixtures/{f['id']}/"
    star = next(team for team in teams if str(team.id) == f["team_a"]).members.get(role="player").user
    outsider = {"score_a": 3, "score_b": 0, "scorers": [{"player_id": str(person().id), "count": 1}]}
    assert code(h.put(url, outsider, format="json")) == "not_a_player"
    too_many = {"score_a": 1, "score_b": 0, "scorers": [{"player_id": str(star.id), "count": 2}]}
    assert code(h.put(url, too_many, format="json")) == "too_many_goals"
    right = {"score_a": 3, "score_b": 0, "scorers": [{"player_id": str(star.id), "count": 2}]}
    top = h.put(url, right, format="json").json()["tournament"]["scorers"][0]
    assert (top["user_id"], top["goals"]) == (str(star.id), 2)
    star.stats.refresh_from_db()
    assert star.stats.goals == 2
    h.put(url, {"score_a": 0, "score_b": 0}, format="json")  # a correction
    star.stats.refresh_from_db()
    assert star.stats.goals == 0, "corrected everywhere"
    assert client_of(captains[0]).put(url, right, format="json").status_code == 403


def test_signing_up(client_of, person, team_of):
    host, captain, player = person(money=500), person(money=100), person(money=100)
    team_of(captain, player)
    cup = new_cup(client_of(host)).json()["tournament"]["id"]
    url = f"{V1}/tournaments/{cup}/entry/"
    assert client_of(player).put(url).status_code == 403
    c = client_of(captain)
    assert c.put(url).status_code == 200 and money(captain) == [0]
    assert code(c.put(url)) == "already"
    poor = person("Poor")
    team_of(poor)
    assert code(client_of(poor).put(url)) == "insufficient_funds"
    assert Tournament.objects.get().entries.count() == 1, "no place without the fee"
    assert c.delete(url).status_code == 200 and money(captain) == [100]


def test_calling_it_off_returns_everything(client_of, person, team_of):
    host, captain = person(money=500), person(money=100)
    team_of(captain)
    c = client_of(host)
    cup = new_cup(c, prize=600).json()["tournament"]["id"]
    client_of(captain).put(f"{V1}/tournaments/{cup}/entry/")
    assert money(host, captain) == [200, 0]
    assert client_of(captain).delete(f"{V1}/tournaments/{cup}/").status_code == 403
    assert c.delete(f"{V1}/tournaments/{cup}/").json()["tournament"]["state"] == "cancelled"
    assert money(host, captain) == [500, 100]
    assert code(c.delete(f"{V1}/tournaments/{cup}/")) == "closed"


def test_starting_early_completes_the_prize(client_of, person, team_of):
    host = person(money=500)
    h = client_of(host)
    cup = new_cup(h, max_teams=4, prize=400).json()["tournament"]["id"]
    assert money(host) == [500], "four fees would cover it"
    for i in range(3):
        captain = person(money=100)
        team_of(captain, name=f"ف{i}")
        assert code(h.post(f"{V1}/tournaments/{cup}/start/")) == "too_few_teams"
        client_of(captain).put(f"{V1}/tournaments/{cup}/entry/")
    assert h.post(f"{V1}/tournaments/{cup}/start/").json()["tournament"]["state"] == "ongoing"
    assert money(host) == [400], "one fee is missing, the organiser adds it"


@pytest.mark.parametrize(("teams", "state"), [(3, "ongoing"), (2, "cancelled")])
def test_the_first_day_decides(client_of, person, team_of, teams, state):
    host = person(money=500)
    cup = new_cup(client_of(host), max_teams=4, prize=300).json()["tournament"]["id"]
    for i in range(teams):
        captain = person(money=100)
        team_of(captain, name=f"ف{i}")
        client_of(captain).put(f"{V1}/tournaments/{cup}/entry/")
    Tournament.objects.update(first_day=today())
    jobs.run_all()
    assert Tournament.objects.get().state == state
    if state == "cancelled":
        assert in_all_wallets() == 500 + 100 * teams


def test_the_ledger_explains_every_balance(cup):
    for wallet in Wallet.objects.all():
        moves = LedgerEntry.objects.filter(wallet=wallet).values_list("amount", flat=True)
        assert sum(moves) == wallet.balance
