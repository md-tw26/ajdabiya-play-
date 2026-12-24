"""Teams: making one, who joins and leaves, and who leads it."""

from django.db import IntegrityError, transaction
from django.utils import timezone

from accounts.models import Role, User
from chat import people as chat_people
from chat import service as chat
from chat.models import ThreadKind
from core.errors import ApiError, conflict, forbidden, not_found
from notifications.models import NoticeKind
from notifications.service import notify, settle
from realtime import live
from social.models import Answer
from teams.models import Team, TeamMember, TeamRequest, TeamRole
from uploads import service as uploads
from uploads.models import UploadKind

MOST_PLAYERS = 30
LEADERS = (TeamRole.CAPTAIN, TeamRole.VICE)


def find(team_id) -> Team:
    team = Team.objects.filter(id=team_id, closed_at=None).first()
    if team is None:
        raise not_found("team")
    return team


def role_in(team: Team, user: User) -> str | None:
    return team.members.filter(user=user).values_list("role", flat=True).first()


def leader_ids(team: Team | None) -> list:
    if team is None:
        return []
    return list(team.members.filter(role__in=LEADERS).values_list("user_id", flat=True))


def _must_lead(team: Team, user: User) -> str:
    role = role_in(team, user)
    if role not in LEADERS:
        raise forbidden("Only the captain and the vice captain can do this.")
    return role


def thread_of(team: Team):
    return chat.group_thread(ThreadKind.TEAM, team=team, ar=team.name_ar, en=team.name_en)


def _changed(team: Team, *also) -> None:
    live.changed("teams", id=team.id)
    if also:
        live.changed("me", users=also)


# ---------------------------------------------------------------- making ----

_PLAIN = ("short_name", "color", "bio", "recruiting", "needs")


def _apply(team: Team, user: User, form: dict) -> None:
    if "name" in form:
        team.name_ar = team.name_en = form["name"].strip()
    for name in _PLAIN:
        if name in form:
            setattr(team, name, form[name])
    team.short_name = team.short_name.strip().upper()
    if "crest_id" in form:
        team.crest = uploads.mine(user, form["crest_id"], UploadKind.IMAGE)
    if "cover_id" in form:
        team.cover = uploads.mine(user, form["cover_id"], UploadKind.IMAGE)


@transaction.atomic
def create(user: User, form: dict) -> Team:
    if TeamMember.objects.filter(user=user).exists():
        raise conflict("in_a_team", "Leave your team first.")
    team = Team(city=user.city)
    _apply(team, user, form)
    team.save()
    TeamMember.objects.create(team=team, user=user, role=TeamRole.CAPTAIN, number=user.number)
    if user.role == Role.PLAYER:
        User.objects.filter(pk=user.pk).update(role=Role.CAPTAIN)
    User.objects.filter(pk=user.pk).update(looking_for_team=False)
    TeamRequest.objects.filter(user=user, state=Answer.PENDING).update(
        state=Answer.DECLINED, answered_at=timezone.now()
    )
    thread = thread_of(team)
    chat_people.add_people(thread, [user.id])
    chat.system_line(thread, "تم إنشاء الفريق. ادعُ لاعبيك!", "Team created. Invite your players!")
    _changed(team, user.id)
    return team


@transaction.atomic
def update(team: Team, user: User, form: dict) -> Team:
    _must_lead(team, user)
    _apply(team, user, form)
    team.save()
    thread = thread_of(team)
    if thread.title_ar != team.name_ar:
        thread.title_ar, thread.title_en = team.name_ar, team.name_en
        thread.save(update_fields=["title_ar", "title_en"])
    _changed(team)
    return team


# --------------------------------------------------------------- joining ----


def _free_number(team: Team, wanted: int) -> int:
    used = set(team.members.values_list("number", flat=True))
    return next(n for n in [wanted, *range(1, 100)] if n not in used)


def _add(team: Team, user: User) -> None:
    """Puts a player in the squad and the team's chat."""
    Team.objects.select_for_update().get(pk=team.pk)
    if team.members.count() >= MOST_PLAYERS:
        raise conflict("team_full", "The squad is full.")
    try:
        with transaction.atomic():
            TeamMember.objects.create(team=team, user=user, number=_free_number(team, user.number))
    except IntegrityError as already:
        raise conflict("in_a_team", "This player is in a team.") from already
    User.objects.filter(pk=user.pk).update(looking_for_team=False)
    TeamRequest.objects.filter(user=user, state=Answer.PENDING).update(
        state=Answer.DECLINED, answered_at=timezone.now()
    )
    thread = thread_of(team)
    chat_people.add_people(thread, [user.id])
    chat.system_line(thread, f"انضم {user.name} إلى الفريق", f"{user.name_en or user.name} joined the team")
    _changed(team, user.id)


@transaction.atomic
def ask(team: Team, user: User, message: str) -> TeamRequest:
    if TeamMember.objects.filter(user=user).exists():
        raise conflict("in_a_team", "Leave your team first.")
    row, made = TeamRequest.objects.get_or_create(
        team=team, user=user, invite=False, state=Answer.PENDING, defaults={"message": message.strip()}
    )
    if made:
        for leader in leader_ids(team):
            notify(
                leader,
                NoticeKind.JOIN,
                f"يريد الانضمام إلى {team.name_ar}",
                f"wants to join {team.name_en}",
                actor=user,
                ref_type="teamRequest",
                ref=row.id,
                actionable=True,
            )
        live.changed("teamRequests", users=[user.id, *leader_ids(team)], id=team.id)
    return row


@transaction.atomic
def take_back(team: Team, user: User) -> None:
    for row in TeamRequest.objects.filter(team=team, user=user, invite=False, state=Answer.PENDING):
        settle("teamRequest", row.id, accepted=False)
        row.delete()
    live.changed("teamRequests", users=[user.id, *leader_ids(team)], id=team.id)


@transaction.atomic
def invite(team: Team, by: User, player: User) -> TeamRequest:
    _must_lead(team, by)
    if TeamMember.objects.filter(user=player).exists():
        raise conflict("in_a_team", "This player is in a team.")
    if chat_people.blocked_either_way(by.id, player.id):
        raise ApiError("blocked", "You cannot invite this person.", 403)
    row, made = TeamRequest.objects.get_or_create(team=team, user=player, invite=True, state=Answer.PENDING)
    if made:
        notify(
            player.id,
            NoticeKind.JOIN,
            f"يدعوك للانضمام إلى {team.name_ar}",
            f"invites you to join {team.name_en}",
            actor=by,
            ref_type="teamRequest",
            ref=row.id,
            actionable=True,
        )
        live.changed("teamRequests", users=[player.id, *leader_ids(team)], id=team.id)
    return row


@transaction.atomic
def answer(request_id, user: User, *, accept: bool) -> TeamRequest:
    """A leader answers a player's request; a player answers an invitation."""
    row = (
        TeamRequest.objects.select_for_update(of=("self",))
        .select_related("team", "user")
        .filter(id=request_id, state=Answer.PENDING, team__closed_at=None)
        .first()
    )
    if row is None:
        raise not_found("request")
    if row.invite:
        if row.user_id != user.id:
            raise not_found("request")
    else:
        _must_lead(row.team, user)
    if accept:
        _add(row.team, row.user)
    row.state = Answer.ACCEPTED if accept else Answer.DECLINED
    row.answered_at = timezone.now()
    row.save(update_fields=["state", "answered_at"])
    settle("teamRequest", row.id, accepted=accept)
    leaders = leader_ids(row.team)
    if row.invite:
        for leader in leaders:
            notify(
                leader,
                NoticeKind.JOIN,
                f"قبل دعوتك إلى {row.team.name_ar}"
                if accept
                else f"اعتذر عن الانضمام إلى {row.team.name_ar}",
                f"accepted your invitation to {row.team.name_en}"
                if accept
                else f"declined your invitation to {row.team.name_en}",
                actor=user,
                ref_type="team",
                ref=row.team_id,
            )
    else:
        notify(
            row.user_id,
            NoticeKind.JOIN,
            f"قبلك فريق {row.team.name_ar}" if accept else f"اعتذر فريق {row.team.name_ar} عن طلبك",
            f"{row.team.name_en} accepted you" if accept else f"{row.team.name_en} declined your request",
            ref_type="team",
            ref=row.team_id,
        )
    live.changed("teamRequests", users=[row.user_id, *leaders], id=row.team_id)
    return row


# --------------------------------------------------------------- leading ----


@transaction.atomic
def leave(team: Team, user: User) -> None:
    """When the captain leaves, the vice captain leads, or else whoever has been
    there longest. When nobody is left the team is closed."""
    Team.objects.select_for_update().get(pk=team.pk)
    mine = team.members.filter(user=user).first()
    if mine is None:
        return
    was_captain = mine.role == TeamRole.CAPTAIN
    mine.delete()
    if was_captain:
        rest = team.members.order_by("joined_at", "id")
        heir = rest.filter(role=TeamRole.VICE).first() or rest.first()
        if heir:
            TeamMember.objects.filter(pk=heir.pk).update(role=TeamRole.CAPTAIN)
            notify(
                heir.user_id,
                NoticeKind.JOIN,
                f"أصبحت قائد {team.name_ar}",
                f"You are now the captain of {team.name_en}",
                ref_type="team",
                ref=team.id,
            )
        else:
            Team.objects.filter(pk=team.pk).update(closed_at=timezone.now(), recruiting=False)
    thread = thread_of(team)
    chat.leave_group(thread, user.id)
    chat.system_line(thread, f"غادر {user.name} الفريق", f"{user.name_en or user.name} left the team")
    _changed(team, user.id)


@transaction.atomic
def remove(team: Team, by: User, user_id) -> None:
    _must_lead(team, by)
    row = team.members.select_related("user").filter(user_id=user_id).first()
    if row is None:
        raise not_found("player")
    if row.role == TeamRole.CAPTAIN or row.user_id == by.id:
        raise forbidden("The captain cannot be removed.")
    row.delete()
    chat.leave_group(thread_of(team), user_id)
    notify(
        user_id,
        NoticeKind.JOIN,
        f"لم تعد ضمن فريق {team.name_ar}",
        f"You are no longer in {team.name_en}",
        ref_type="team",
        ref=team.id,
    )
    _changed(team, user_id)


@transaction.atomic
def set_role(team: Team, by: User, user_id, role: str) -> None:
    """The captain names a vice captain (one at a time) or hands over the team."""
    if role_in(team, by) != TeamRole.CAPTAIN:
        raise forbidden("Only the captain can do this.")
    row = team.members.filter(user_id=user_id).first()
    if row is None or row.user_id == by.id:
        raise not_found("player")
    if role == TeamRole.CAPTAIN:
        team.members.filter(user=by).update(role=TeamRole.PLAYER)
    elif role == TeamRole.VICE:
        team.members.filter(role=TeamRole.VICE).update(role=TeamRole.PLAYER)
    team.members.filter(pk=row.pk).update(role=role)
    told = {
        TeamRole.CAPTAIN: (f"أصبحت قائد {team.name_ar}", f"You are now the captain of {team.name_en}"),
        TeamRole.VICE: (f"أصبحت نائب قائد {team.name_ar}", f"You are now vice captain of {team.name_en}"),
    }
    if role in told:
        notify(user_id, NoticeKind.JOIN, *told[role], actor=None, ref_type="team", ref=team.id)
    _changed(team, user_id, by.id)
