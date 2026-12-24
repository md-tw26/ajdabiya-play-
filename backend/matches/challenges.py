"""One team challenges another: send, accept, decline, or answer with another
time. An accepted challenge becomes a match, with the pitch booked if the hour
is still free."""

from datetime import timedelta

from django.db import transaction
from django.utils import timezone

from accounts.models import User
from bookings import service as bookings
from chat import people as chat_people
from chat import service as chat
from core.errors import ApiError, conflict, forbidden, not_found
from core.text import spoken_time
from matches import service as matches
from matches.models import Challenge, ChallengeState, Match, MatchKind, MatchPlayer, MatchState, Side
from notifications.models import NoticeKind
from notifications.service import notify, notify_many, settle
from realtime import live
from teams.models import Team, TeamMember
from teams.service import LEADERS, leader_ids
from venues.models import Venue

MINUTES = 60
DEFAULT_PLAYERS = 10


def team_led_by(user: User) -> Team:
    row = TeamMember.objects.select_related("team").filter(user=user, role__in=LEADERS).first()
    if row is None:
        raise forbidden("Only a captain or a vice captain can handle challenges.")
    return row.team


def _changed(challenge: Challenge) -> None:
    members = TeamMember.objects.filter(team__in=[challenge.from_team_id, challenge.to_team_id])
    live.changed("challenges", users=members.values_list("user_id", flat=True), id=challenge.id)


def _tell(challenge: Challenge, by: User) -> None:
    when_ar, when_en = spoken_time(challenge.at)
    for leader in leader_ids(challenge.to_team):
        notify(
            leader,
            NoticeKind.CHALLENGE,
            f"يتحدّى فريقك باسم {challenge.from_team.name_ar} {when_ar}",
            f"challenges your team for {challenge.from_team.name_en} {when_en}",
            actor=by,
            ref_type="challenge",
            ref=challenge.id,
            actionable=True,
        )
    _changed(challenge)


@transaction.atomic
def send(user: User, *, to_team_id, at, venue_id=None, message: str = "") -> Challenge:
    mine = team_led_by(user)
    other = Team.objects.filter(id=to_team_id, closed_at=None).first()
    if other is None or other.id == mine.id:
        raise not_found("team")
    if at <= timezone.now():
        raise ApiError("in_past", "Choose a time that has not passed.")
    if Challenge.objects.filter(from_team=mine, to_team=other, state=ChallengeState.PENDING).exists():
        raise conflict("already_sent", "Your last challenge to this team is waiting for an answer.")
    challenge = Challenge.objects.create(
        from_team=mine,
        to_team=other,
        sent_by=user,
        at=at,
        venue=Venue.objects.filter(id=venue_id, state="active").first() if venue_id else None,
        message=message.strip(),
    )
    _tell(challenge, user)
    return challenge


def _waiting(challenge_id) -> Challenge:
    challenge = (
        Challenge.objects.select_for_update(of=("self",))
        .select_related("from_team", "to_team", "venue", "sent_by")
        .filter(id=challenge_id)
        .first()
    )
    if challenge is None:
        raise not_found("challenge")
    if challenge.state != ChallengeState.PENDING:
        raise conflict("answered", "This challenge was answered.")
    return challenge


def _close(challenge: Challenge, state: ChallengeState) -> None:
    challenge.state, challenge.answered_at = state, timezone.now()
    challenge.save(update_fields=["state", "answered_at", "match"])
    settle("challenge", challenge.id, accepted=state == ChallengeState.ACCEPTED)
    _changed(challenge)


@transaction.atomic
def answer(user: User, challenge_id, *, accept: bool) -> Challenge:
    challenge = _waiting(challenge_id)
    if team_led_by(user).id != challenge.to_team_id:
        raise forbidden("This challenge is not for your team.")
    if accept:
        if challenge.at <= timezone.now():
            raise conflict("past", "The proposed time has passed. Suggest another.")
        challenge.match = _arrange(challenge, user)
    _close(challenge, ChallengeState.ACCEPTED if accept else ChallengeState.DECLINED)
    ours = challenge.to_team
    notify_many(
        leader_ids(challenge.from_team),
        NoticeKind.CHALLENGE,
        f"قبل {ours.name_ar} تحديكم" if accept else f"اعتذر {ours.name_ar} عن تحديكم",
        f"{ours.name_en} accepted your challenge" if accept else f"{ours.name_en} declined your challenge",
        ref_type="match" if accept else "challenge",
        ref=challenge.match_id if accept else challenge.id,
    )
    return challenge


@transaction.atomic
def counter(user: User, challenge_id, at) -> Challenge:
    """ "Not then, but how about …": closes this one and sends one back."""
    challenge = _waiting(challenge_id)
    mine = team_led_by(user)
    if mine.id != challenge.to_team_id:
        raise forbidden("This challenge is not for your team.")
    if at <= timezone.now():
        raise ApiError("in_past", "Choose a time that has not passed.")
    _close(challenge, ChallengeState.COUNTERED)
    Challenge.objects.filter(
        from_team=mine, to_team=challenge.from_team, state=ChallengeState.PENDING
    ).update(state=ChallengeState.DECLINED, answered_at=timezone.now())
    back = Challenge.objects.create(
        from_team=mine,
        to_team=challenge.from_team,
        sent_by=user,
        at=at,
        venue=challenge.venue,
        message="اقتراح وقت بديل",
        answers=challenge,
    )
    _tell(back, user)
    return back


@transaction.atomic
def withdraw(user: User, challenge_id) -> None:
    challenge = _waiting(challenge_id)
    if team_led_by(user).id != challenge.from_team_id:
        raise forbidden("This challenge is not yours.")
    _close(challenge, ChallengeState.DECLINED)


def _arrange(challenge: Challenge, accepted_by: User) -> Match:
    """The match both captains agreed on. They are in; everyone else in the two
    teams is told and confirms their own place."""
    venue = challenge.venue
    booking = bookings.book_for_challenge(accepted_by, venue, challenge.at, MINUTES) if venue else None
    needed = venue.players if venue else DEFAULT_PLAYERS
    total = booking.total if booking else (venue.price_per_hour if venue else 0)
    organiser = challenge.sent_by or accepted_by
    match = Match.objects.create(
        kind=MatchKind.CHALLENGE,
        start=challenge.at,
        minutes=MINUTES,
        venue=venue,
        created_by=organiser,
        players_needed=needed,
        cost_per_player=-(-total // needed),
        level=organiser.level,
        team_a=challenge.from_team,
        team_b=challenge.to_team,
        state=MatchState.CONFIRMED,
        booking=booking,
        note=challenge.message,
    )
    MatchPlayer.objects.create(match=match, user=organiser, side=Side.A)
    MatchPlayer.objects.create(match=match, user=accepted_by, side=Side.B)
    thread = matches.thread_of(match)
    chat_people.add_people(thread, [organiser.id, accepted_by.id])
    chat.system_line(
        thread, "اتفق الفريقان على المباراة. بالتوفيق!", "The teams agreed on the match. Good luck!"
    )
    ar, en = matches.about(match)
    squads = TeamMember.objects.filter(team__in=[match.team_a_id, match.team_b_id])
    notify_many(
        squads.exclude(user__in=[organiser, accepted_by]).values_list("user_id", flat=True),
        NoticeKind.MATCH,
        f"لفريقك مباراة {ar}. أكّد مشاركتك",
        f"Your team has a match {en}. Confirm you are playing",
        ref_type="match",
        ref=match.id,
    )
    live.changed("matches", id=match.id)
    return match


def expire_old() -> int:
    """Challenges nobody answered before their own time are closed."""
    late = Challenge.objects.filter(
        state=ChallengeState.PENDING, at__lte=timezone.now() - timedelta(minutes=1)
    )
    ids = list(late.values_list("id", flat=True))
    for challenge_id in ids:
        settle("challenge", challenge_id, accepted=False)
    Challenge.objects.filter(id__in=ids).update(state=ChallengeState.DECLINED, answered_at=timezone.now())
    return len(ids)
