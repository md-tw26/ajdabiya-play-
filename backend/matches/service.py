"""Matches: arranging one, taking a place, and results that both sides agree on."""

from datetime import timedelta

from django.db import transaction
from django.db.models import F, Q
from django.utils import timezone

from accounts.models import User
from bookings import service as bookings
from bookings.models import Booking, BookingState
from chat import people as chat_people
from chat import service as chat
from chat.models import ThreadKind
from core.errors import ApiError, conflict, forbidden, not_found
from core.text import spoken_clock, spoken_time
from matches import stats
from matches.models import Match, MatchKind, MatchPlayer, MatchState, PlayerRating, Side
from notifications.models import NoticeKind
from notifications.service import notify, notify_many
from realtime import live
from teams.models import Team, TeamMember
from teams.service import leader_ids

FEWEST = 4
AUTO_CONFIRM_AFTER = timedelta(hours=24)


def lock(match_id) -> Match:
    match = (
        Match.objects.select_for_update(of=("self",))
        .select_related("venue", "team_a", "team_b", "booking", "created_by")
        .filter(id=match_id)
        .first()
    )
    if match is None:
        raise not_found("match")
    return match


def player_ids(match: Match) -> list:
    return list(match.players.values_list("user_id", flat=True))


def about(match: Match) -> tuple[str, str]:
    """ "في ملعب الواحة يوم الجمعة 25 ديسمبر الساعة 8:00 م" in both languages."""
    ar, en = spoken_time(match.start)
    if match.venue:
        ar = f"في {match.venue.name_ar} {ar}"
        en = f"at {match.venue.name_en or match.venue.name_ar} {en}"
    return ar, en


def thread_of(match: Match):
    ar = f"مباراة {match.venue.name_ar}" if match.venue else "مباراة"
    en = f"Match at {match.venue.name_en or match.venue.name_ar}" if match.venue else "Match"
    return chat.group_thread(ThreadKind.MATCH, match=match, ar=ar, en=en)


def _changed(match: Match) -> None:
    live.changed("matches", id=match.id)


def side_of(match: Match, user_id) -> str:
    if not (match.team_a_id and match.team_b_id):
        return ""
    team = TeamMember.objects.filter(user_id=user_id).values_list("team_id", flat=True).first()
    return {match.team_a_id: Side.A, match.team_b_id: Side.B}.get(team, "")


# ------------------------------------------------------------- arranging ----


@transaction.atomic
def create(user: User, form: dict) -> Match:
    """Arranges a match, around a booking of mine when `booking_id` is given."""
    booking = None
    if form.get("booking_id"):
        booking = (
            Booking.objects.select_for_update(of=("self",))
            .select_related("venue")
            .filter(id=form["booking_id"], user=user, state=BookingState.CONFIRMED)
            .first()
        )
        if booking is None or booking.end <= timezone.now() or hasattr(booking, "match"):
            raise not_found("booking")
        venue, start, minutes = booking.venue, booking.start, booking.minutes
    else:
        from venues.models import Venue

        venue = Venue.objects.filter(id=form.get("venue_id"), state="active").first()
        start, minutes = form.get("start"), form.get("minutes") or 60
        if venue is None or start is None or start <= timezone.now():
            raise ApiError("bad_time", "Choose a pitch and a time that has not passed.")
    needed = form["players_needed"]
    if not FEWEST <= needed <= venue.players:
        raise ApiError("bad_size", f"Between {FEWEST} and {venue.players} players.")
    total = booking.total if booking else (venue.price_per_hour * minutes + 30) // 60
    match = Match.objects.create(
        kind=form["kind"],
        start=start,
        minutes=minutes,
        venue=venue,
        created_by=user,
        players_needed=needed,
        cost_per_player=-(-total // needed),  # rounded up to a whole dinar
        level=form["level"],
        note=form["note"].strip(),
        booking=booking,
        state=MatchState.CONFIRMED if booking else MatchState.OPEN,
    )
    MatchPlayer.objects.create(match=match, user=user)
    thread = thread_of(match)
    chat_people.add_people(thread, [user.id])
    chat.system_line(
        thread, "تم إنشاء المباراة. شارك الرابط مع اللاعبين!", "Match created. Share it with players!"
    )
    _changed(match)
    return match


@transaction.atomic
def join(match_id, user: User) -> Match:
    match = lock(match_id)
    if match.players.filter(user=user).exists():
        return match
    if match.state in (MatchState.CANCELLED, MatchState.FINISHED):
        raise conflict("closed", "This match is over.")
    if match.end <= timezone.now():
        raise conflict("past", "This match has been played.")
    if match.players.count() >= match.players_needed:
        raise conflict("full", "All places are taken.")
    side = side_of(match, user.id)
    if match.team_a_id and match.team_b_id and not side:
        raise forbidden("Only players of the two teams can join.")
    if chat_people.blocked_either_way(user.id, match.created_by_id):
        raise ApiError("blocked", "You cannot join this match.", 403)
    others = MatchPlayer.objects.filter(
        user=user,
        match__state__in=[MatchState.OPEN, MatchState.CONFIRMED],
        match__start__lt=match.end,
        match__start__gt=match.start - timedelta(hours=3),
    ).select_related("match")
    if any(o.match.end > match.start for o in others):
        raise conflict("clash", "You have another match at this time.")
    MatchPlayer.objects.create(match=match, user=user, side=side)
    thread = thread_of(match)
    chat_people.add_people(thread, [user.id])
    chat.system_line(
        thread, f"انضم {user.name} إلى المباراة", f"{user.name_en or user.name} joined the match"
    )
    ar, en = about(match)
    notify(
        match.created_by_id,
        NoticeKind.MATCH,
        f"انضم إلى مباراتك {ar}",
        f"joined your match {en}",
        actor=user,
        ref_type="match",
        ref=match.id,
    )
    _changed(match)
    return match


@transaction.atomic
def leave(match_id, user: User) -> Match:
    match = lock(match_id)
    if match.is_over:
        raise conflict("closed", "This match is over.")
    if match.created_by_id == user.id:
        raise conflict("creator", "Cancel the match instead of leaving it.")
    if match.players.filter(user=user).delete()[0]:
        thread = thread_of(match)
        chat.leave_group(thread, user.id)
        chat.system_line(thread, f"غادر {user.name} المباراة", f"{user.name_en or user.name} left the match")
        ar, en = about(match)
        notify(
            match.created_by_id,
            NoticeKind.MATCH,
            f"غادر مباراتك {ar}",
            f"left your match {en}",
            actor=user,
            ref_type="match",
            ref=match.id,
        )
        _changed(match)
    return match


@transaction.atomic
def cancel(match_id, user: User) -> Match:
    match = lock(match_id)
    leaders = {*leader_ids(match.team_a), *leader_ids(match.team_b)}
    if match.created_by_id != user.id and user.id not in leaders:
        raise forbidden("Only the organiser can cancel the match.")
    if match.is_over:
        raise conflict("closed", "This match is over.")
    _cancelled(match, by=user)
    if match.booking:
        bookings.cancel_with_match(match.booking, user)
    return match


def _cancelled(match: Match, by: User | None) -> None:
    Match.objects.filter(pk=match.pk).update(state=MatchState.CANCELLED)
    match.state = MatchState.CANCELLED
    ar, en = about(match)
    notify_many(
        [i for i in player_ids(match) if by is None or i != by.id],
        NoticeKind.MATCH,
        f"أُلغيت المباراة {ar}",
        f"The match {en} was cancelled",
        ref_type="match",
        ref=match.id,
    )
    _changed(match)


def pitch_lost(match: Match) -> None:
    """The booking under a match was cancelled, so the match is off."""
    if match.state in (MatchState.OPEN, MatchState.CONFIRMED):
        _cancelled(match, by=None)


# --------------------------------------------------------------- results ----


def _between_teams(match: Match) -> bool:
    return bool(match.team_a_id and match.team_b_id)


def may_enter(match: Match, user: User) -> bool:
    if match.created_by_id == user.id:
        return True
    if _between_teams(match):
        return user.id in {*leader_ids(match.team_a), *leader_ids(match.team_b)}
    return match.players.filter(user=user).exists()


def confirmers(match: Match) -> set:
    """Who can confirm the score that was entered: the leaders of the other
    team, or in an open match any other player."""
    if match.result_by_id is None:
        return set()
    if _between_teams(match):
        a, b = set(leader_ids(match.team_a)), set(leader_ids(match.team_b))
        entered_by = side_of(match, match.result_by_id)
        if entered_by == Side.A:
            return b
        return a if entered_by == Side.B else a | b
    return set(player_ids(match)) - {match.result_by_id}


@transaction.atomic
def enter_result(match_id, user: User, form: dict) -> Match:
    match = lock(match_id)
    if match.state == MatchState.CANCELLED or match.start > timezone.now():
        raise conflict("not_played", "The result is entered after the match.")
    if match.result_confirmed_at:
        raise conflict("already_confirmed", "This result is final.")
    if match.result_by_id and match.result_by_id != user.id:
        raise conflict("already_entered", "The other side entered a result. Confirm it or object.")
    if not may_enter(match, user):
        raise forbidden("Only the organiser and the players can enter the result.")
    match.score_a, match.score_b = form["score_a"], form["score_b"]
    _write_goals(match, form.get("players") or [])
    mvp = form.get("mvp_id")
    match.mvp_id = mvp if mvp and match.players.filter(user_id=mvp).exists() else None
    match.result_by, match.result_at = user, timezone.now()
    match.state = MatchState.FINISHED
    match.save()
    ar, en = about(match)
    notify_many(
        confirmers(match),
        NoticeKind.MATCH,
        f"أدخل نتيجة المباراة {ar}: {match.score_a} - {match.score_b}. أكّدها لتُحتسب",
        f"entered the result {match.score_a} - {match.score_b} of the match {en}. Confirm it so it counts",
        actor=user,
        ref_type="match",
        ref=match.id,
    )
    _changed(match)
    return match


def _write_goals(match: Match, lines: list[dict]) -> None:
    rows = {p.user_id: p for p in match.players.all()}
    for row in rows.values():
        row.goals = row.assists = 0
    for line in lines:
        row = rows.get(line["user_id"])
        if row is None:
            raise ApiError("not_a_player", "This person did not play.")
        row.goals, row.assists = line["goals"], line["assists"]
    if _between_teams(match):
        for side, score in ((Side.A, match.score_a), (Side.B, match.score_b)):
            if sum(r.goals for r in rows.values() if r.side == side) > score:
                raise ApiError("too_many_goals", "The scorers have more goals than the team.")
    elif sum(r.goals for r in rows.values()) > match.score_a + match.score_b:
        raise ApiError("too_many_goals", "The scorers have more goals than the match.")
    MatchPlayer.objects.bulk_update(rows.values(), ["goals", "assists"])


@transaction.atomic
def confirm_result(match_id, user: User) -> Match:
    match = lock(match_id)
    if match.result_confirmed_at:
        return match
    if match.score_a is None or user.id not in confirmers(match):
        raise forbidden("The other side confirms the result.")
    _count(match)
    ar, en = about(match)
    notify(
        match.result_by_id,
        NoticeKind.MATCH,
        f"أكّد نتيجة المباراة {ar}: {match.score_a} - {match.score_b}",
        f"confirmed the result {match.score_a} - {match.score_b} of the match {en}",
        actor=user,
        ref_type="match",
        ref=match.id,
    )
    return match


def _count(match: Match) -> None:
    """The score is final: the teams' records and the players' numbers move."""
    match.result_confirmed_at = timezone.now()
    match.save(update_fields=["result_confirmed_at"])
    if _between_teams(match):
        _add_to_record(match.team_a_id, match.score_a, match.score_b)
        _add_to_record(match.team_b_id, match.score_b, match.score_a)
        live.changed("teams", id=match.team_a_id)
        live.changed("teams", id=match.team_b_id)
    stats.recompute(player_ids(match))
    _changed(match)


def _add_to_record(team_id, scored: int, conceded: int) -> None:
    column = "wins" if scored > conceded else "losses" if scored < conceded else "draws"
    Team.objects.filter(pk=team_id).update(
        goals_for=F("goals_for") + scored,
        goals_against=F("goals_against") + conceded,
        **{column: F(column) + 1},
    )


@transaction.atomic
def dispute_result(match_id, user: User) -> Match:
    """ "That was not the score": the entry is wiped and can be made again."""
    match = lock(match_id)
    if match.result_confirmed_at:
        raise conflict("already_confirmed", "This result is final.")
    if match.score_a is None or user.id not in confirmers(match):
        raise forbidden("The other side answers the result.")
    entered_by = match.result_by_id
    match.score_a = match.score_b = match.mvp = match.result_by = match.result_at = None
    match.disputes += 1
    match.save()
    match.players.update(goals=0, assists=0)
    ar, en = about(match)
    notify(
        entered_by,
        NoticeKind.MATCH,
        f"اعترض على نتيجة المباراة {ar}. اتفقا ثم أدخلها من جديد",
        f"objected to the result of the match {en}. Agree on it, then enter it again",
        actor=user,
        ref_type="match",
        ref=match.id,
    )
    _changed(match)
    return match


def confirm_silent_results() -> int:
    """After a day without an objection the entered score counts."""
    late = Match.objects.filter(
        result_confirmed_at=None, score_a__isnull=False, result_at__lte=timezone.now() - AUTO_CONFIRM_AFTER
    )
    done = 0
    for match_id in list(late.values_list("id", flat=True)):
        with transaction.atomic():
            match = lock(match_id)
            if match.result_confirmed_at is None and match.score_a is not None:
                _count(match)
                done += 1
    return done


# --------------------------------------------------------------- ratings ----


@transaction.atomic
def rate(match_id, user: User, marks: list[dict]) -> None:
    """Marks (1-10) for people I played with, once the match is over."""
    match = lock(match_id)
    ids = set(player_ids(match))
    if user.id not in ids:
        raise forbidden("Only players of the match can rate.")
    if match.state == MatchState.CANCELLED or match.end > timezone.now():
        raise conflict("not_played", "Ratings open after the match.")
    for mark in marks:
        if mark["user_id"] not in ids or mark["user_id"] == user.id:
            raise ApiError("not_a_player", "You can rate the other players of this match.")
        PlayerRating.objects.update_or_create(
            match=match, rater=user, player_id=mark["user_id"], defaults={"score": mark["score"]}
        )
    stats.recompute([m["user_id"] for m in marks])
    live.changed("people", users=[m["user_id"] for m in marks])


def remind() -> int:
    """Three hours before kick-off the players get a nudge, once."""
    now = timezone.now()
    soon = Match.objects.filter(
        ~Q(state__in=[MatchState.CANCELLED, MatchState.FINISHED]),
        reminded=False,
        start__gt=now,
        start__lte=now + timedelta(hours=3),
    ).select_related("venue")
    for match in soon:
        with transaction.atomic():
            if not Match.objects.filter(pk=match.pk, reminded=False).update(reminded=True):
                continue
            ar, en = spoken_clock(match.start)
            ar, en = f"مباراتك اليوم الساعة {ar}", f"Your match is today at {en}"
            if match.venue:
                ar += f" في {match.venue.name_ar}"
                en += f" at {match.venue.name_en or match.venue.name_ar}"
            notify_many(player_ids(match), NoticeKind.MATCH, ar, en, ref_type="match", ref=match.id)
    return len(soon)


KINDS_TO_CREATE = (MatchKind.OPEN, MatchKind.FRIENDLY)
