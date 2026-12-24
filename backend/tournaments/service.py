"""Tournaments: opening one, signing teams up, playing it, and the money.

Every dinar has an owner at all times. Fees and the organiser's deposit leave
wallets when they are paid; at the end the prize goes to the champion's captain
and the rest to the organiser; if the tournament is called off everyone gets
back what they paid.
"""

from datetime import datetime, time, timedelta

from django.db import transaction
from django.db.models import Sum

from accounts.models import User
from bookings.hours import LOCAL, today
from core.errors import ApiError, conflict, forbidden, not_found
from matches import stats
from notifications.models import NoticeKind
from notifications.service import notify, notify_many
from realtime import live
from teams.models import Team, TeamMember, TeamRole
from teams.service import LEADERS, leader_ids
from tournaments.models import Entry, Fixture, FixtureGoals, Tournament, TournamentState
from tournaments.schedule import round_robin, table
from venues.models import Venue
from wallet import ledger
from wallet.models import EntryKind

FEWEST_TEAMS = 3
FIRST_KICK_OFF = time(18)


def lock(tournament_id) -> Tournament:
    row = (
        Tournament.objects.select_for_update(of=("self",))
        .select_related("organizer")
        .filter(id=tournament_id)
        .first()
    )
    if row is None:
        raise not_found("tournament")
    return row


def runs(user: User, t: Tournament) -> bool:
    return t.organizer_id == user.id or user.is_staff


def _changed(t: Tournament) -> None:
    live.changed("tournaments", id=t.id)


def _everyone(t: Tournament) -> list:
    teams = t.entries.values("team_id")
    return list(TeamMember.objects.filter(team_id__in=teams).values_list("user_id", flat=True))


# --------------------------------------------------------------- opening ----


def deposit_for(prize: int, fee: int, teams: int) -> int:
    """What the organiser must put in so the prize is certain to be there."""
    return max(0, prize - fee * teams)


@transaction.atomic
def create(user: User, form: dict) -> Tournament:
    if form["first_day"] <= today():
        raise ApiError("in_past", "The first day must be tomorrow or later.")
    deposit = deposit_for(form["prize"], form["fee"], form["max_teams"])
    t = Tournament.objects.create(
        name_ar=form["name"].strip(),
        name_en=form["name"].strip(),
        organizer=user,
        first_day=form["first_day"],
        last_day=form["first_day"] + timedelta(days=7 * (_rounds(form["max_teams"]) - 1)),
        max_teams=form["max_teams"],
        fee=form["fee"],
        prize=form["prize"],
        deposit=deposit,
        about_ar=form["about"].strip(),
        about_en=form["about"].strip(),
        venue=Venue.objects.filter(id=form["venue_id"]).first() if form.get("venue_id") else None,
    )
    if deposit:
        ledger.move(
            user,
            -deposit,
            EntryKind.PAYMENT,
            f"ضمان جائزة {t.name_ar}",
            f"Prize deposit: {t.name_en}",
            ref=str(t.id),
            once_key=f"tournament:{t.id}:deposit",
        )
    _changed(t)
    return t


def _rounds(teams: int) -> int:
    return teams - 1 if teams % 2 == 0 else teams


# ----------------------------------------------------------- signing up ----


def _led_team(user: User) -> Team:
    row = TeamMember.objects.select_related("team").filter(user=user, role__in=LEADERS).first()
    if row is None:
        raise forbidden("Only a captain or a vice captain can sign a team up.")
    return row.team


@transaction.atomic
def enter(tournament_id, user: User) -> Tournament:
    team = _led_team(user)
    t = lock(tournament_id)
    if t.state != TournamentState.REGISTRATION:
        raise conflict("closed", "Sign-ups are over.")
    count = t.entries.count()
    if t.entries.filter(team=team).exists():
        raise conflict("already", "Your team is in.")
    if count >= t.max_teams:
        raise conflict("full", "All places are taken.")
    entry = Entry.objects.create(tournament=t, team=team, paid_by=user, fee=t.fee, position=count)
    if t.fee:
        ledger.move(
            user,
            -t.fee,
            EntryKind.PAYMENT,
            f"رسوم {t.name_ar}",
            f"{t.name_en} entry fee",
            ref=str(t.id),
            once_key=f"entry:{entry.id}:fee",
        )
    notify(
        t.organizer_id,
        NoticeKind.TOURNAMENT,
        f"سجّل {team.name_ar} في {t.name_ar}",
        f"signed {team.name_en} up for {t.name_en}",
        actor=user,
        ref_type="tournament",
        ref=t.id,
    )
    if count + 1 == t.max_teams:
        _start(t)
    _changed(t)
    return t


def _refund_entry(t: Tournament, entry: Entry) -> None:
    if entry.fee:
        ledger.move(
            entry.paid_by,
            entry.fee,
            EntryKind.REFUND,
            f"استرداد رسوم {t.name_ar}",
            f"Refund: {t.name_en}",
            ref=str(t.id),
            once_key=f"entry:{entry.id}:refund",
        )


@transaction.atomic
def pull_out(tournament_id, user: User) -> Tournament:
    team = _led_team(user)
    t = lock(tournament_id)
    if t.state != TournamentState.REGISTRATION:
        raise conflict("closed", "The tournament has started.")
    entry = t.entries.select_related("paid_by").filter(team=team).first()
    if entry is None:
        raise not_found("entry")
    _refund_entry(t, entry)
    entry.delete()
    _changed(t)
    return t


# --------------------------------------------------------------- playing ----


def _start(t: Tournament) -> None:
    """Draws the fixtures: a round a week, matches an hour apart."""
    teams = list(t.entries.order_by("position", "id").values_list("team_id", flat=True))
    first = datetime.combine(t.first_day, FIRST_KICK_OFF, LOCAL)
    rounds = round_robin(teams)
    Fixture.objects.bulk_create(
        [
            Fixture(
                tournament=t,
                round=number + 1,
                team_a_id=a,
                team_b_id=b,
                at=first + timedelta(days=7 * number, hours=i),
                venue=t.venue,
            )
            for number, pairs in enumerate(rounds)
            for i, (a, b) in enumerate(pairs)
        ]
    )
    t.state = TournamentState.ONGOING
    t.last_day = t.first_day + timedelta(days=7 * (len(rounds) - 1))
    t.save()
    notify_many(
        {*_everyone(t), t.organizer_id},
        NoticeKind.TOURNAMENT,
        f"انطلقت بطولة {t.name_ar}. جدول المباريات جاهز",
        f"{t.name_en} has started. The fixtures are ready",
        ref_type="tournament",
        ref=t.id,
    )


@transaction.atomic
def start_now(tournament_id, user: User) -> Tournament:
    """The organiser starts before every place is taken. Fewer fees may no
    longer cover the prize; then the organiser's wallet adds the difference."""
    t = lock(tournament_id)
    if not runs(user, t):
        raise forbidden()
    if t.state != TournamentState.REGISTRATION:
        raise conflict("closed", "The tournament has started.")
    count = t.entries.count()
    if count < FEWEST_TEAMS:
        raise conflict("too_few_teams", f"At least {FEWEST_TEAMS} teams are needed.")
    missing = deposit_for(t.prize, t.fee, count) - t.deposit
    if missing > 0:
        ledger.move(
            t.organizer,
            -missing,
            EntryKind.PAYMENT,
            f"إكمال جائزة {t.name_ar}",
            f"Completing the prize of {t.name_en}",
            ref=str(t.id),
            once_key=f"tournament:{t.id}:top-up",
        )
        t.deposit += missing
    _start(t)
    _changed(t)
    return t


@transaction.atomic
def record(tournament_id, fixture_id, user: User, form: dict) -> Tournament:
    """Enters (or corrects) a score and its scorers. The last score of the last
    round decides the champion and pays the prize."""
    t = lock(tournament_id)
    if not runs(user, t):
        raise forbidden("Only the organiser enters the results.")
    if t.state != TournamentState.ONGOING:
        raise conflict("closed", "The tournament is not running.")
    fixture = t.fixtures.filter(id=fixture_id).first()
    if fixture is None:
        raise not_found("fixture")
    before = list(fixture.goals.values_list("player_id", flat=True))
    lines = form.get("scorers") or []
    _write_scorers(fixture, form["score_a"], form["score_b"], lines)
    fixture.score_a, fixture.score_b = form["score_a"], form["score_b"]
    fixture.save(update_fields=["score_a", "score_b"])
    stats.recompute([*before, *(line["player_id"] for line in lines)])
    if not t.fixtures.filter(score_a=None).exists():
        _finish(t)
    _changed(t)
    return t


def _write_scorers(fixture: Fixture, score_a: int, score_b: int, lines: list[dict]) -> None:
    squads = dict(
        TeamMember.objects.filter(team__in=[fixture.team_a_id, fixture.team_b_id]).values_list(
            "user_id", "team_id"
        )
    )
    total = {fixture.team_a_id: 0, fixture.team_b_id: 0}
    fixture.goals.all().delete()
    rows = []
    for line in lines:
        team = squads.get(line["player_id"])
        if team is None:
            raise ApiError("not_a_player", "This player is in neither team.")
        total[team] += line["count"]
        rows.append(
            FixtureGoals(fixture=fixture, team_id=team, player_id=line["player_id"], count=line["count"])
        )
    if total[fixture.team_a_id] > score_a or total[fixture.team_b_id] > score_b:
        raise ApiError("too_many_goals", "The scorers have more goals than the team.")
    FixtureGoals.objects.bulk_create(rows)


def standings(t: Tournament) -> list:
    teams = list(t.entries.order_by("position", "id").values_list("team_id", flat=True))
    played = t.fixtures.filter(score_a__isnull=False)
    return table(teams, list(played.values_list("team_a_id", "team_b_id", "score_a", "score_b")))


def _finish(t: Tournament) -> None:
    champion = Team.objects.get(pk=standings(t)[0].team)
    t.state, t.champion = TournamentState.FINISHED, champion
    t.save(update_fields=["state", "champion"])
    captain = champion.members.select_related("user").filter(role=TeamRole.CAPTAIN).first()
    pot = t.deposit + (t.entries.aggregate(n=Sum("fee"))["n"] or 0)
    given = 0
    if t.prize and captain:
        given = min(t.prize, pot)
        ledger.move(
            captain.user,
            given,
            EntryKind.PRIZE,
            f"جائزة {t.name_ar}",
            f"{t.name_en} prize",
            ref=str(t.id),
            once_key=f"tournament:{t.id}:prize",
        )
    if pot > given:
        ledger.move(
            t.organizer,
            pot - given,
            EntryKind.TRANSFER,
            f"رصيد {t.name_ar} بعد الجائزة",
            f"{t.name_en}: what is left after the prize",
            ref=str(t.id),
            once_key=f"tournament:{t.id}:rest",
        )
    notify_many(
        {*_everyone(t), t.organizer_id},
        NoticeKind.TOURNAMENT,
        f"انتهت {t.name_ar} وتوّج بها {champion.name_ar} 🏆",
        f"{t.name_en} is over. {champion.name_en} are champions 🏆",
        ref_type="tournament",
        ref=t.id,
    )


# ---------------------------------------------------------- calling it off ----


@transaction.atomic
def call_off(tournament_id, user: User | None) -> Tournament:
    """Only before it starts. Everyone gets back what they paid."""
    t = lock(tournament_id)
    if user is not None and not runs(user, t):
        raise forbidden()
    if t.state != TournamentState.REGISTRATION:
        raise conflict("closed", "The tournament has started.")
    for entry in t.entries.select_related("paid_by"):
        _refund_entry(t, entry)
    if t.deposit:
        ledger.move(
            t.organizer,
            t.deposit,
            EntryKind.REFUND,
            f"استرداد ضمان {t.name_ar}",
            f"Deposit back: {t.name_en}",
            ref=str(t.id),
            once_key=f"tournament:{t.id}:deposit-back",
        )
    t.state = TournamentState.CANCELLED
    t.save(update_fields=["state"])
    leaders = [i for e in t.entries.select_related("team") for i in leader_ids(e.team)]
    notify_many(
        {*leaders, t.organizer_id} - {user.id if user else None},
        NoticeKind.TOURNAMENT,
        f"أُلغيت بطولة {t.name_ar} وأُعيدت الرسوم",
        f"{t.name_en} was called off and the fees were returned",
        ref_type="tournament",
        ref=t.id,
    )
    _changed(t)
    return t


def open_the_day() -> int:
    """On its first day a tournament starts with the teams it has, or is called
    off if there are too few or the prize cannot be covered."""
    due = Tournament.objects.filter(state=TournamentState.REGISTRATION, first_day__lte=today())
    ids = list(due.values_list("id", flat=True))
    for tournament_id in ids:
        try:
            start_now(tournament_id, Tournament.objects.get(pk=tournament_id).organizer)
        except ApiError:
            call_off(tournament_id, None)
    return len(ids)
