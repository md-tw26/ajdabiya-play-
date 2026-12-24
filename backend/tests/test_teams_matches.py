from datetime import timedelta

import pytest
from django.utils import timezone

from accounts.models import PlayerStats, User
from bookings.models import Booking
from core import jobs
from matches.models import Challenge, Match, MatchPlayer
from notifications.models import Notification
from tests.conftest import at, code
from tests.test_booking import confirm, hold

pytestmark = pytest.mark.django_db
V1 = "/api/v1"
TEAM = {
    "name": "نسور أجدابيا",
    "short_name": "aje",
    "color": 0xFF1F7A8C,
    "bio": "",
    "recruiting": True,
    "needs": ["gk"],
}


def roles(team):
    return dict(team.members.values_list("user__name", "role"))


# ----------------------------------------------------------------- teams ----


def test_making_a_team(client_of, person):
    captain = person("Captain", number=8, looking_for_team=True)
    c = client_of(captain)
    team = c.post(f"{V1}/teams/", TEAM).json()["team"]
    assert team["short_name"] == "AJE" and team["members"] == [
        {"user_id": str(captain.id), "role": "captain", "number": 8}
    ]
    captain.refresh_from_db()
    assert captain.role == "captain" and not captain.looking_for_team
    assert code(c.post(f"{V1}/teams/", TEAM)) == "in_a_team", "one team at a time"
    assert [t["kind"] for t in c.get(f"{V1}/threads/").json()["threads"]] == ["team"]


def test_asking_to_join(client_of, person, team_of):
    captain, vice, player = person("Captain"), person("Vice"), person("Player", number=1)
    team = team_of(captain, vice, vice=vice)
    p = client_of(player)
    request = p.post(f"{V1}/teams/{team.id}/ask/", {"message": "حارس"}).json()["request"]
    p.post(f"{V1}/teams/{team.id}/ask/", {"message": "مرة أخرى"})
    assert Notification.objects.filter(ref_type="teamRequest").count() == 2, "each leader once"
    assert (
        client_of(person()).post(f"{V1}/teams/requests/{request['id']}/", {"accept": True}).status_code == 403
    )
    assert p.post(f"{V1}/teams/requests/{request['id']}/", {"accept": True}).status_code == 403
    done = client_of(vice).post(f"{V1}/teams/requests/{request['id']}/", {"accept": True}).json()["team"]
    assert next(m for m in done["members"] if m["user_id"] == str(player.id))["number"] == 3, (
        "1 and 2 are worn"
    )
    assert Notification.objects.filter(ref_type="teamRequest", accepted=True).count() == 2, (
        "both notices settle"
    )
    assert (
        client_of(captain).post(f"{V1}/teams/requests/{request['id']}/", {"accept": True}).status_code == 404
    )


def test_an_invitation_is_the_players_to_answer(client_of, person, team_of):
    captain, player = person(), person("Player")
    team = team_of(captain)
    invite = (
        client_of(captain)
        .post(f"{V1}/teams/{team.id}/invite/", {"user_id": str(player.id)})
        .json()["request"]
    )
    assert (
        client_of(captain).post(f"{V1}/teams/requests/{invite['id']}/", {"accept": True}).status_code == 404
    )
    client_of(player).post(f"{V1}/teams/requests/{invite['id']}/", {"accept": True})
    assert team.members.filter(user=player).exists()


def test_the_captaincy_passes_on(client_of, person, team_of):
    captain, old, vice = person("Captain"), person("Old"), person("Vice")
    team = team_of(captain, old, vice, vice=vice)
    client_of(captain).post(f"{V1}/teams/{team.id}/leave/")
    assert roles(team) == {"Old": "player", "Vice": "captain"}
    client_of(vice).post(f"{V1}/teams/{team.id}/leave/")
    assert roles(team) == {"Old": "captain"}
    client_of(old).post(f"{V1}/teams/{team.id}/leave/")
    assert client_of().get(f"{V1}/teams/{team.id}/").status_code == 404, "an empty team closes"


def test_roles_in_a_team(client_of, person, team_of):
    captain, a, b = person("Captain"), person("A"), person("B")
    team = team_of(captain, a, b, vice=a)

    def member(user, target):
        return client_of(user), f"{V1}/teams/{team.id}/players/{target.id}/"

    c, url = member(a, b)
    assert c.patch(url, {"role": "captain"}).status_code == 403, "a vice captain names nobody"
    c, url = member(captain, b)
    c.patch(url, {"role": "vice"})
    assert roles(team) == {"Captain": "captain", "A": "player", "B": "vice"}
    c, url = member(b, captain)
    assert c.delete(url).status_code == 403
    c, url = member(captain, a)
    c.patch(url, {"role": "captain"})
    assert roles(team) == {"Captain": "player", "A": "captain", "B": "vice"}
    c, url = member(b, captain)
    assert c.delete(url).status_code == 200 and team.members.count() == 2
    assert client_of(captain).patch(f"{V1}/teams/{team.id}/", {"bio": "x"}).status_code == 403


# --------------------------------------------------------------- matches ----


def new_match(client, venue, hour=20, *, players=4, book=True):
    body = {"kind": "open", "players_needed": players, "level": "beginner"}
    if book:
        body["booking_id"] = confirm(client, hold(client, venue, at(1, hour)), "cash").json()["booking"]["id"]
    else:
        body.update(venue_id=str(venue.id), start=at(1, hour).isoformat(), minutes=60)
    return client.post(f"{V1}/matches/", body)


def test_a_match_on_a_booking(client_of, person, pitch):
    c = client_of(person())
    made = new_match(c, pitch()).json()["match"]
    assert (made["state"], made["cost_per_player"]) == ("confirmed", 30)
    assert c.get(f"{V1}/bookings/").json()["bookings"][0]["match_id"] == made["id"]
    booking = Booking.objects.get().id
    again = c.post(f"{V1}/matches/", {"kind": "open", "players_needed": 4, "booking_id": str(booking)})
    assert again.status_code == 404, "one match per booking"


def test_places_in_a_match(client_of, person, pitch):
    host, venue = person("Host"), pitch()
    match = new_match(client_of(host), venue).json()["match"]["id"]
    url = f"{V1}/matches/{match}/place/"
    players = [person(f"P{i}") for i in range(4)]
    answers = [client_of(p).put(url).status_code for p in players]
    assert answers == [200, 200, 200, 409], "four places, the host has one"
    assert client_of(players[0]).put(url).status_code == 200, "joining twice changes nothing"
    assert MatchPlayer.objects.filter(match=match).count() == 4
    other = new_match(client_of(person()), pitch(name_ar="آخر"), 20, book=False).json()["match"]["id"]
    assert code(client_of(players[0]).put(f"{V1}/matches/{other}/place/")) == "clash"
    assert code(client_of(host).delete(url)) == "creator"
    assert client_of(players[0]).delete(url).status_code == 200
    assert client_of(players[3]).put(url).status_code == 200


def test_cancelling_a_match_gives_the_pitch_back(client_of, person, pitch):
    host, player = person(), person()
    c = client_of(host)
    match = new_match(c, pitch()).json()["match"]["id"]
    client_of(player).put(f"{V1}/matches/{match}/place/")
    assert client_of(player).post(f"{V1}/matches/{match}/cancel/").status_code == 403
    assert c.post(f"{V1}/matches/{match}/cancel/").json()["match"]["state"] == "cancelled"
    assert Booking.objects.get().state == "cancelled"
    assert Notification.objects.filter(user=player, kind="match", text_ar__contains="أُلغيت").exists()


def test_cancelling_the_booking_calls_the_match_off(client_of, person, pitch):
    c = client_of(person())
    match = new_match(c, pitch()).json()["match"]["id"]
    c.post(f"{V1}/bookings/{Booking.objects.get().id}/cancel/")
    assert Match.objects.get(id=match).state == "cancelled"


# --------------------------------------------------------------- results ----


@pytest.fixture
def derby(person, team_of, pitch):
    """A finished-by-the-clock match between two teams of two."""
    a1, a2, b1, b2 = (person(n) for n in ("A1", "A2", "B1", "B2"))
    team_a, team_b = team_of(a1, a2, name="أ"), team_of(b1, b2, name="ب")
    match = Match.objects.create(
        kind="challenge",
        start=timezone.now() - timedelta(hours=2),
        venue=pitch(),
        created_by=a1,
        players_needed=10,
        team_a=team_a,
        team_b=team_b,
        state="confirmed",
    )
    for user, side in ((a1, "a"), (a2, "a"), (b1, "b"), (b2, "b")):
        MatchPlayer.objects.create(match=match, user=user, side=side)
    return match, {"a1": a1, "a2": a2, "b1": b1, "b2": b2}


def result(client, match, a=3, b=1, **more):
    return client.post(
        f"{V1}/matches/{match.id}/result/", {"score_a": a, "score_b": b, **more}, format="json"
    )


def answer(client, match, accept):
    return client.post(f"{V1}/matches/{match.id}/result/answer/", {"accept": accept})


def test_a_result_counts_when_the_other_side_agrees(client_of, derby):
    match, who = derby
    lines = [
        {"user_id": str(who["a2"].id), "goals": 2, "assists": 1},
        {"user_id": str(who["b1"].id), "goals": 1},
    ]
    assert result(client_of(who["b2"]), match).status_code == 403, "only leaders enter it"
    sent = result(client_of(who["a1"]), match, players=lines, mvp_id=str(who["a2"].id))
    assert sent.json()["match"]["can_confirm"] is False
    match.team_a.refresh_from_db()
    assert match.team_a.wins == 0, "nothing counts yet"
    assert answer(client_of(who["a2"]), match, True).status_code == 403, "not your own side"
    assert answer(client_of(who["b2"]), match, True).status_code == 403, "not a leader"
    assert client_of(who["b1"]).get(f"{V1}/matches/{match.id}/").json()["match"]["can_confirm"] is True
    for _ in range(2):
        assert answer(client_of(who["b1"]), match, True).status_code == 200
    match.team_a.refresh_from_db()
    match.team_b.refresh_from_db()
    assert (match.team_a.wins, match.team_a.goals_for, match.team_b.losses) == (1, 3, 1), "once"
    stats = PlayerStats.objects.get(user=who["a2"])
    assert (stats.matches, stats.goals, stats.assists, stats.wins, stats.mvp, stats.form) == (
        1,
        2,
        1,
        1,
        1,
        ["W"],
    )
    assert PlayerStats.objects.get(user=who["b1"]).losses == 1
    assert code(result(client_of(who["a1"]), match)) == "already_confirmed"


def test_an_objection_wipes_the_score(client_of, derby):
    match, who = derby
    result(client_of(who["a1"]), match, 9, 0)
    assert code(result(client_of(who["b1"]), match, 0, 9)) == "already_entered"
    assert answer(client_of(who["b1"]), match, False).json()["match"]["score_a"] is None
    match.refresh_from_db()
    assert match.disputes == 1
    assert result(client_of(who["b1"]), match, 2, 2).status_code == 200, "either side can enter it again"
    assert answer(client_of(who["a1"]), match, True).status_code == 200


def test_scorers_cannot_outscore_the_team(client_of, derby):
    match, who = derby
    lines = [{"user_id": str(who["b1"].id), "goals": 2}]
    assert code(result(client_of(who["a1"]), match, 3, 1, players=lines)) == "too_many_goals"
    match.refresh_from_db()
    assert match.score_a is None


def test_a_day_of_silence_confirms(client_of, derby):
    match, who = derby
    result(client_of(who["a1"]), match)
    assert "silent results" not in jobs.run_all()
    Match.objects.update(result_at=timezone.now() - timedelta(hours=25))
    assert jobs.run_all()["silent results"] == 1
    match.team_a.refresh_from_db()
    assert match.team_a.wins == 1


def test_no_result_before_the_match(client_of, derby):
    match, who = derby
    Match.objects.update(start=timezone.now() + timedelta(hours=1))
    assert code(result(client_of(who["a1"]), match)) == "not_played"


def test_marks_from_teammates(client_of, derby, person):
    match, who = derby
    url = f"{V1}/matches/{match.id}/ratings/"
    for rater, mark in (("a1", 8), ("b1", 7)):
        sent = client_of(who[rater]).post(
            url, {"marks": [{"user_id": str(who["a2"].id), "score": mark}]}, format="json"
        )
        assert sent.status_code == 200
    assert PlayerStats.objects.get(user=who["a2"]).rating == 7.5
    own = {"marks": [{"user_id": str(who["a1"].id), "score": 10}]}
    assert code(client_of(who["a1"]).post(url, own, format="json")) == "not_a_player"
    assert client_of(person()).post(url, own, format="json").status_code == 403


# ------------------------------------------------------------ challenges ----


@pytest.fixture
def rivals(person, team_of):
    a, b = person("CapA", money=0), person("CapB")
    a_player, b_player = person("PlayerA"), person("PlayerB")
    return a, b, team_of(a, a_player, name="أ"), team_of(b, b_player, name="ب"), a_player


def challenge(client, team, venue=None, when=None):
    body = {"to_team_id": str(team.id), "at": (when or at(3, 20)).isoformat(), "message": "جاهزين؟"}
    if venue:
        body["venue_id"] = str(venue.id)
    return client.post(f"{V1}/challenges/", body)


def test_accepting_a_challenge_makes_the_match(client_of, rivals, pitch):
    a, b, _, team_b, a_player = rivals
    venue = pitch()
    assert challenge(client_of(a_player), team_b, venue).status_code == 403
    sent = challenge(client_of(a), team_b, venue).json()["challenge"]
    assert code(challenge(client_of(a), team_b, venue)) == "already_sent"
    url = f"{V1}/challenges/{sent['id']}/answer/"
    assert client_of(a).post(url, {"accept": True}).status_code == 403, "not your own challenge"
    done = client_of(b).post(url, {"accept": True}).json()
    match = done["match"]
    assert done["challenge"]["state"] == "accepted" and done["challenge"]["match_id"] == match["id"]
    assert {(p["user_id"], p["side"]) for p in match["players"]} == {(str(a.id), "a"), (str(b.id), "b")}
    assert match["booking_id"] and Booking.objects.get().method == "cash"
    assert Notification.objects.filter(user=a_player, ref=match["id"]).exists(), "the squad is told"
    joined = client_of(a_player).put(f"{V1}/matches/{match['id']}/place/").json()["match"]
    assert joined["players"][-1]["side"] == "a"
    assert code(client_of(b).post(url, {"accept": False})) == "answered"


def test_a_stranger_cannot_join_a_team_match(client_of, rivals, person):
    a, b, _, team_b, _ = rivals
    sent = challenge(client_of(a), team_b).json()["challenge"]["id"]
    match = client_of(b).post(f"{V1}/challenges/{sent}/answer/", {"accept": True}).json()["match"]["id"]
    assert client_of(person()).put(f"{V1}/matches/{match}/place/").status_code == 403


def test_the_match_is_on_even_if_the_hour_is_gone(client_of, rivals, person, pitch):
    a, b, _, team_b, _ = rivals
    venue = pitch()
    sent = challenge(client_of(a), team_b, venue).json()["challenge"]["id"]
    quick = client_of(person())
    confirm(quick, hold(quick, venue, at(3, 20)), "cash")
    match = client_of(b).post(f"{V1}/challenges/{sent}/answer/", {"accept": True}).json()["match"]
    assert match["booking_id"] is None and match["state"] == "confirmed"


def test_suggesting_another_time(client_of, rivals):
    a, b, team_a, team_b, _ = rivals
    sent = challenge(client_of(a), team_b).json()["challenge"]["id"]
    back = (
        client_of(b)
        .post(f"{V1}/challenges/{sent}/counter/", {"at": at(4, 21).isoformat()})
        .json()["challenge"]
    )
    assert back["to_team_id"] == str(team_a.id) and Challenge.objects.get(id=sent).state == "countered"
    done = client_of(a).post(f"{V1}/challenges/{back['id']}/answer/", {"accept": True}).json()
    assert done["match"]["start"].startswith(
        at(4, 21).astimezone(timezone.get_fixed_timezone(0)).strftime("%Y-%m-%dT%H")
    )


def test_withdrawing_and_expiring(client_of, rivals):
    a, b, _, team_b, _ = rivals
    sent = challenge(client_of(a), team_b).json()["challenge"]["id"]
    assert client_of(b).delete(f"{V1}/challenges/{sent}/").status_code == 403
    assert client_of(a).delete(f"{V1}/challenges/{sent}/").status_code == 204
    challenge(client_of(a), team_b)
    Challenge.objects.filter(state="pending").update(at=timezone.now() - timedelta(minutes=5))
    assert jobs.run_all()["old challenges"] == 1


def test_players_are_reminded_once(client_of, person, pitch):
    host = person()
    new_match(client_of(host), pitch(), book=False)
    Match.objects.update(start=timezone.now() + timedelta(hours=2))
    assert jobs.run_all()["reminders"] == 1 and "reminders" not in jobs.run_all()
    assert Notification.objects.filter(user=host, text_ar__startswith="مباراتك اليوم").count() == 1


def test_statistics_can_be_hidden(client_of, derby):
    match, who = derby
    result(client_of(who["a1"]), match)
    answer(client_of(who["b1"]), match, True)
    url = f"{V1}/people/{who['a2'].id}/matches/"
    assert len(client_of(who["b1"]).get(url).json()["matches"]) == 1
    User.objects.filter(pk=who["a2"].pk).update(show_stats=False)
    assert client_of(who["b1"]).get(url).json()["hidden"] is True
