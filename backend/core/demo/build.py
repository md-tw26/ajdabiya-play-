"""Fills an empty database with a small, lively, invented Ajdabiya: players,
teams, pitches, posts, matches and conversations.

`data.json` holds the content with times written relative to "now" (minutes
ago, or [days from today, hour]), so the app always looks fresh. Nobody in it
is real. `manage.py seed_demo` runs this, and refuses on a live server.
"""

import json
import random
from datetime import datetime, timedelta
from pathlib import Path

from django.contrib.auth.hashers import make_password
from django.db import transaction
from django.utils import timezone

from accounts.models import Follow, PlayerStats, Role, User
from bookings.hours import LOCAL
from bookings.models import Booking, BookingState, PayMethod
from core.demo.social import add_conversations, add_posts, add_stories
from core.ids import uuid7
from core.models import City, District
from matches.models import Challenge, ChallengeState, Match, MatchPlayer, MatchState
from matches.service import side_of
from notifications.models import NoticeKind, Notification
from social.models import Answer
from teams.models import Team, TeamMember, TeamRequest, TeamRole
from tournaments.models import Entry, Fixture, FixtureGoals, Tournament, TournamentState
from tournaments.service import deposit_for, standings
from venues.models import Venue, VenueReview, VenueState
from wallet.models import EntryKind, LedgerEntry, Wallet

PASSWORD = "Play@2026"
# Offered on the sign-in screen while developing: two rival captains, a player
# without a team, a pitch owner and an organiser.
SHOWCASE = ("youssef.mb", "anas.kilani", "badr.jz", "waha.owner", "mounir.org")
ME = "u_me"
FOLDER = Path(__file__).parent


class Build:
    """Keeps what was made so far, by the names used in `data.json`."""

    def __init__(self):
        self.data = json.loads((FOLDER / "data.json").read_text(encoding="utf-8"))
        self.now = timezone.now()
        self.dice = random.Random(7)  # the same town every time
        self.city = City.objects.get(slug="ajdabiya")
        self.districts = {d.name_ar: d for d in District.objects.filter(city=self.city)}
        self.users: dict[str, User] = {}
        self.teams: dict[str, Team] = {}
        self.venues: dict[str, Venue] = {}
        self.bookings: dict[str, Booking] = {}
        self.matches: dict[str, Match] = {}

    def ago(self, minutes: int) -> datetime:
        return self.now - timedelta(minutes=minutes)

    def at(self, slot: list[int]) -> datetime:
        day = self.now.astimezone(LOCAL).date() + timedelta(days=slot[0])
        return datetime.combine(day, datetime.min.time(), LOCAL) + timedelta(hours=slot[1])

    @property
    def players(self) -> list[User]:
        return [u for u in self.users.values() if u.role not in (Role.ADMIN, Role.OWNER, Role.ORGANIZER)]

    def some(self, count: int, but=()) -> list[User]:
        pool = [u for u in self.users.values() if u.role != Role.ADMIN and u not in but]
        return self.dice.sample(pool, min(count, len(pool)))


@transaction.atomic
def fill(admin_password: str | None = PASSWORD) -> Build:
    """`admin_password`: on a trial that others can reach it must be a secret."""
    b = Build()
    _people(b, admin_password)
    _teams(b)
    _venues(b)
    add_posts(b)
    add_stories(b)
    _bookings(b)
    _matches(b)
    _tournaments(b)
    _wallets(b)
    add_conversations(b)
    _waiting_for_me(b)
    _past_weeks(b)
    return b


# ---------------------------------------------------------------- people ----


def _people(b: Build, admin_password: str | None) -> None:
    hashed = make_password(PASSWORD)  # once: this is slow on purpose
    for i, row in enumerate(b.data["users"]):
        joined = b.ago(row["days"] * 1440 + i)
        user = User(
            id=uuid7(joined),
            created_at=joined,
            phone="+218912345678" if row["id"] == ME else f"+2189250{i:05d}",
            email="demo@ajdabiyaplay.ly" if row["id"] == ME else None,
            username=row["username"],
            name=row["name"],
            name_en=row["name_en"],
            role=row["role"],
            bio=row["bio"],
            city=b.city,
            district=b.districts.get(row["district"]),
            position=row["position"],
            foot=row["foot"],
            level=row["level"],
            number=row["number"],
            looking_for_team=row["looking"],
            verified=row["verified"],
            profile_done=True,
            last_seen_at=b.ago(b.dice.randint(5, 3000)),
        )
        if row["id"] == "u_support":
            user.phone = None
            user.set_unusable_password()
        else:
            user.password = hashed
        user.save()
        b.users[row["id"]] = user
        if user.role in (Role.PLAYER, Role.CAPTAIN):
            PlayerStats.objects.create(user=user, earlier=row["stats"], **row["stats"])
    admin = User.objects.create_superuser(None, admin_password, name="مدير التجربة", username="admin")
    admin.profile_done = True
    admin.save()

    me, team = b.users[ME], b.users["u_support"]
    fame = {row["id"]: row["followers"] for row in b.data["users"]}
    links = {(me.id, b.users[name].id) for name in b.data["following"]}
    for a in b.users.values():
        for c_name, c in b.users.items():
            if a is c or a is team or a is me:
                continue
            if b.dice.random() < min(0.75, 0.12 + fame[c_name] / 900):
                links.add((a.id, c.id))
        if a is not team:
            links.add((a.id, team.id))
    Follow.objects.bulk_create([Follow(follower_id=a, followed_id=c) for a, c in links])


def _teams(b: Build) -> None:
    for row in b.data["teams"]:
        founded = b.ago(row["days"] * 1440)
        wins, draws, losses, scored, conceded = row["record"]
        team = Team.objects.create(
            id=uuid7(founded),
            created_at=founded,
            name_ar=row["name"][0],
            name_en=row["name"][1],
            short_name=row["short"][:4],
            color=row["color"],
            bio=row["bio"],
            city=b.city,
            recruiting=row["recruiting"],
            needs=row["needs"],
            wins=wins,
            draws=draws,
            losses=losses,
            goals_for=scored,
            goals_against=conceded,
        )
        b.teams[row["id"]] = team
        for i, (user, role, number) in enumerate(row["members"]):
            TeamMember.objects.create(
                team=team,
                user=b.users[user],
                role=role,
                number=number,
                joined_at=founded + timedelta(days=i),
            )
            if role == TeamRole.CAPTAIN:
                User.objects.filter(pk=b.users[user].pk, role=Role.PLAYER).update(role=Role.CAPTAIN)
    for row in b.data["requests"]:
        TeamRequest.objects.create(
            id=uuid7(b.ago(row["ago"])),
            created_at=b.ago(row["ago"]),
            team=b.teams[row["team"]],
            user=b.users[row["user"]],
            message=row["message"],
        )


def _venues(b: Build) -> None:
    for i, row in enumerate(b.data["venues"]):
        venue = Venue.objects.create(
            owner=b.users[row["owner"]],
            name_ar=row["name"][0],
            name_en=row["name"][1],
            city=b.city,
            district=b.districts.get(row["district"]),
            kind=row["type"],
            surface=row["surface"],
            price_per_hour=row["price"],
            facilities=row["facilities"],
            open_hour=row["open"],
            close_hour=row["close"],
            phone=row["phone"],
            about_ar=row["about"][0],
            about_en=row["about"][1],
            # Invented places around the city, at the distance the app shows.
            latitude=b.city.latitude + (row["km"] / 111) * (1 if i % 2 else -1) * 0.8,
            longitude=b.city.longitude + (row["km"] / 95) * (1 if i % 3 else -1) * 0.6,
            art=row["art"],
            state=VenueState.ACTIVE,
        )
        b.venues[row["id"]] = venue
        for user, stars, text, days in row["reviews"]:
            at = b.ago(days * 1440 + 30)
            VenueReview.objects.create(
                id=uuid7(at), created_at=at, venue=venue, user=b.users[user], stars=stars, text=text
            )


# -------------------------------------------------- bookings and matches ----


def _bookings(b: Build) -> None:
    others = b.some(12, but=[b.users[ME]])
    rows, names = [], []
    for i, row in enumerate(b.data["bookings"]):
        start = b.at(row["at"])
        made = min(b.now, start) - timedelta(hours=b.dice.randint(3, 60))
        user = b.users.get(row["user"]) or others[i % len(others)]
        off = row["state"] == "cancelled"
        paid = row["paid"] or start < b.now
        rows.append(
            Booking(
                id=uuid7(made),
                created_at=made,
                venue=b.venues[row["venue"]],
                user=user,
                period=(start, start + timedelta(minutes=row["minutes"])),
                minutes=row["minutes"],
                state=BookingState.CANCELLED if off else BookingState.CONFIRMED,
                total=row["total"],
                method=row["method"] or PayMethod.CASH,
                paid_at=made if paid else None,
                code=f"AJP-{400_000 + i * 37}",
                refunded=row["total"] if off else 0,
            )
        )
        names.append(row["id"])
    # An hour already taken is skipped, by the same rule that guards real ones.
    Booking.objects.bulk_create(rows, ignore_conflicts=True)
    saved = Booking.objects.in_bulk([r.id for r in rows])
    b.bookings = {name: saved[r.id] for name, r in zip(names, rows, strict=True) if r.id in saved}


def _past_weeks(b: Build) -> None:
    """Evenings already played, so the owners' figures have something to add up."""
    guests = [u for u in b.players if u != b.users[ME]]
    rows = []
    for venue in b.venues.values():
        for day in range(-24, 0):
            for hour in b.dice.sample(range(18, 23), b.dice.randint(1, 3)):
                start = b.at([day, hour])
                made = start - timedelta(hours=b.dice.randint(3, 60))
                method = b.dice.choice([PayMethod.CASH, PayMethod.CASH, PayMethod.WALLET, PayMethod.CARD])
                missed = b.dice.random() < 0.05
                rows.append(
                    Booking(
                        id=uuid7(made),
                        created_at=made,
                        venue=venue,
                        user=b.dice.choice(guests),
                        period=(start, start + timedelta(minutes=60)),
                        minutes=60,
                        state=BookingState.NO_SHOW if missed else BookingState.CONFIRMED,
                        total=venue.price_per_hour,
                        method=method,
                        paid_at=None if missed and method == PayMethod.CASH else start,
                        code=f"AJP-{500_000 + len(rows)}",
                    )
                )
    Booking.objects.bulk_create(rows, ignore_conflicts=True)


def _matches(b: Build) -> None:
    mine = {row["match"]: row["id"] for row in b.data["bookings"] if row["match"]}
    for row in b.data["matches"]:
        start = b.at(row["at"])
        if row["id"] == "m_open3":  # always a match later today, inside opening hours
            hour = min(23, max(16, b.now.astimezone(LOCAL).hour + 2))
            start = b.at([0, hour])
            if start <= b.now:
                start = b.at([1, 17])
        booking = b.bookings.get(mine.get(row["id"], ""))
        if booking and hasattr(booking, "match"):
            booking = None
        made = min(b.now, start) - timedelta(days=1)
        score = row["score"] or [None, None]
        match = Match.objects.create(
            id=uuid7(made),
            created_at=made,
            kind=row["kind"],
            start=booking.start if booking else start,
            minutes=row["minutes"],
            venue=b.venues[row["venue"]],
            created_by=b.users[row["by"]],
            players_needed=row["needed"],
            cost_per_player=row["cost"],
            level=row["level"],
            note=row["note"],
            team_a=b.teams.get(row["a"]),
            team_b=b.teams.get(row["b"]),
            state=MatchState.FINISHED
            if row["score"]
            else (MatchState.CONFIRMED if booking else MatchState.OPEN),
            score_a=score[0],
            score_b=score[1],
            result_by=b.users.get(row["result_by"]),
            # The unconfirmed one is recent, so it still waits for the demo account.
            result_at=(start + timedelta(hours=2) if row["confirmed"] else b.ago(300))
            if row["score"]
            else None,
            result_confirmed_at=start + timedelta(hours=5) if row["confirmed"] else None,
            booking=booking,
            reminded=True,
        )
        b.matches[row["id"]] = match
        for i, name in enumerate(row["players"]):
            user = b.users[name]
            MatchPlayer.objects.create(
                match=match,
                user=user,
                side=side_of(match, user.id),
                joined_at=made + timedelta(minutes=i),
            )
    for row in b.data["challenges"]:
        sent = b.ago(row["ago"])
        accepted = row["state"] == "accepted"
        Challenge.objects.create(
            id=uuid7(sent),
            created_at=sent,
            from_team=b.teams[row["from"]],
            to_team=b.teams[row["to"]],
            sent_by=b.teams[row["from"]].members.get(role="captain").user,
            at=b.at(row["at"]),
            venue=b.venues.get(row["venue"]),
            message=row["message"],
            state=ChallengeState.ACCEPTED if accepted else ChallengeState.PENDING,
            answered_at=sent + timedelta(hours=3) if accepted else None,
            match=b.matches.get("m_done") if accepted else None,
        )


def _tournaments(b: Build) -> None:
    today = b.now.astimezone(LOCAL).date()
    for row in b.data["tournaments"]:
        first = today + timedelta(days=row["first"])
        made = b.ago(max(3, 5 - row["first"]) * 1440)
        organizer = b.users[row["organizer"]]
        t = Tournament.objects.create(
            id=uuid7(made),
            created_at=made,
            name_ar=row["name"][0],
            name_en=row["name"][1][:40],
            organizer=organizer,
            state=row["state"],
            first_day=first,
            last_day=today + timedelta(days=row["last"]),
            max_teams=row["max"],
            fee=row["fee"],
            prize=row["prize"],
            deposit=deposit_for(row["prize"], row["fee"], row["max"]),
            about_ar=row["about"][0],
            about_en=row["about"][1],
            venue=b.venues[row["venue"]],
        )
        for i, name in enumerate(row["teams"]):
            team = b.teams[name]
            captain = team.members.get(role="captain").user
            Entry.objects.create(tournament=t, team=team, paid_by=captain, fee=t.fee, position=i)
        for f in row["fixtures"]:
            score = f["score"] or [None, None]
            fixture = Fixture.objects.create(
                tournament=t,
                round=f["round"],
                team_a=b.teams[f["a"]],
                team_b=b.teams[f["b"]],
                at=b.at(f["at"]),
                venue=t.venue,
                score_a=score[0],
                score_b=score[1],
            )
            if f["score"]:
                _deal_goals(b, fixture)
        if t.state == TournamentState.FINISHED:
            t.champion_id = standings(t)[0].team
            t.save(update_fields=["champion"])


def _deal_goals(b: Build, fixture: Fixture) -> None:
    for team, goals in ((fixture.team_a, fixture.score_a), (fixture.team_b, fixture.score_b)):
        shooters = [m.user for m in team.members.select_related("user") if m.user.position != "gk"]
        tally: dict = {}
        for _ in range(goals if shooters else 0):
            who = b.dice.choice(shooters)
            tally[who] = tally.get(who, 0) + 1
        FixtureGoals.objects.bulk_create(
            [FixtureGoals(fixture=fixture, team=team, player=p, count=n) for p, n in tally.items()]
        )


# ----------------------------------------------------------------- money ----


def _wallets(b: Build) -> None:
    for name, user in b.users.items():
        if user.role == Role.ADMIN:
            continue
        lines = [r for r in b.data["wallet"] if r["state"] == "completed"] if name == ME else []
        if not lines:
            sum_ = b.dice.randrange(100, 700, 50)
            lines = [{"kind": "topUp", "amount": sum_, "title": ["شحن بالبطاقة", "Card top-up"], "ago": 9000}]
        wallet, balance = Wallet.objects.create(user=user), 0
        for i, line in enumerate(sorted(lines, key=lambda r: -r["ago"])):
            balance += line["amount"]
            LedgerEntry.objects.create(
                id=uuid7(b.ago(line["ago"])),
                created_at=b.ago(line["ago"]),
                wallet=wallet,
                kind=EntryKind(line["kind"]),
                amount=line["amount"],
                balance_after=balance,
                title_ar=line["title"][0],
                title_en=line["title"][1],
                once_key=f"demo:{user.id}:{i}",
            )
        wallet.balance = balance
        wallet.save()


# ---------------------------------------------- what waits for the visitor ----


def _waiting_for_me(b: Build) -> None:
    """Notices about things in the sample data that the demo account can act on."""
    me = b.users[ME]

    def tell(minutes, kind, ar, en, actor=None, ref_type="", ref="", actionable=False, read=False):
        at = b.ago(minutes)
        Notification.objects.create(
            id=uuid7(at),
            created_at=at,
            user=me,
            kind=kind,
            actor=actor and b.users[actor],
            text_ar=ar,
            text_en=en,
            ref_type=ref_type,
            ref=str(ref),
            actionable=actionable,
            read_at=at if read else None,
        )

    challenge = Challenge.objects.get(to_team=b.teams["t_nesour"], state=ChallengeState.PENDING)
    tell(25, NoticeKind.CHALLENGE, "تحدّى فريقك نسور أجدابيا", "challenged your team Ajdabiya Eagles",
         "u_anas", "challenge", challenge.id, actionable=True)  # fmt: skip
    for request in TeamRequest.objects.filter(team=b.teams["t_nesour"], state=Answer.PENDING):
        name = next(k for k, u in b.users.items() if u.id == request.user_id)
        minutes = int((b.now - request.created_at).total_seconds() // 60)
        tell(minutes, NoticeKind.JOIN, "يطلب الانضمام إلى نسور أجدابيا", "asked to join Ajdabiya Eagles",
             name, "teamRequest", request.id, actionable=True)  # fmt: skip
    pending = b.matches["m_pending"]
    ar, en = (
        "سجّل نتيجة مباراتكم 5 - 4. أكّدها لتُحتسب",
        "recorded your match result 5 - 4. Confirm it so it counts",
    )
    tell(1500, NoticeKind.MATCH, ar, en, "u_nabil", "match", pending.id)
    tell(
        190, NoticeKind.FOLLOW, "بدأ متابعتك", "started following you", "u_badr", "user", b.users["u_badr"].id
    )
    cup = Tournament.objects.get(state=TournamentState.REGISTRATION)
    ar, en = f"فتح التسجيل في {cup.name_ar}", f"opened sign-ups for {cup.name_en}"
    tell(1560, NoticeKind.TOURNAMENT, ar, en,
         "u_org", "tournament", cup.id, read=True)  # fmt: skip
    if "b_up" in b.bookings:
        tell(1440, NoticeKind.BOOKING, "تم تأكيد حجزك في ملعب الواحة", "Your booking at Al-Waha is confirmed",
             ref_type="booking", ref=b.bookings["b_up"].id, read=True)  # fmt: skip
