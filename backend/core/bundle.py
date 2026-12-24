"""Answers that carry everything they mention.

A post names its author by id, a match names twenty players. If the app had to
ask for each of them, one screen would take dozens of requests. A `Bundle`
collects every id an answer mentions and adds the people, teams and pitches at
the end, each once and with one query per kind:

    bundle = Bundle(request)
    rows = [present_post(p, bundle) for p in posts]
    return bundle.answer(posts=rows)
    → {"posts": […], "included": {"users": […], "teams": […], "venues": […]}}
"""

from django.db.models import Count, OuterRef, Subquery
from django.db.models.functions import Coalesce
from rest_framework.response import Response

from accounts.models import Block, Follow, FollowState, User
from matches.ratings import card_numbers


def bi(ar: str, en: str) -> dict:
    """Text in both languages, the way the app's `Bi` class reads it."""
    return {"ar": ar, "en": en or ar}


def place(row) -> dict | None:
    """A city or a district."""
    return {"id": row.slug, **bi(row.name_ar, row.name_en)} if row else None


def file_url(field, request) -> str:
    return request.build_absolute_uri(field.url) if field else ""


def present_upload(upload, request) -> dict | None:
    if upload is None:
        return None
    return {
        "id": str(upload.id),
        "kind": upload.kind,
        "url": file_url(upload.file, request),
        # A clip has no small picture; the app draws one until it plays.
        "thumb": file_url(upload.thumb, request)
        or ("" if upload.kind == "video" else file_url(upload.file, request)),
        "width": upload.width,
        "height": upload.height,
        "seconds": upload.seconds,
    }


class Bundle:
    def __init__(self, request):
        self.request = request
        user = request.user
        self.viewer: User | None = user if user and user.is_authenticated else None
        self._users: set = set()
        self._teams: set = set()
        self._venues: set = set()

    # ------------------------------------------------------------ mentions --

    def user(self, user_id) -> str | None:
        if user_id is None:
            return None
        self._users.add(user_id)
        return str(user_id)

    def team(self, team_id) -> str | None:
        if team_id is None:
            return None
        self._teams.add(team_id)
        return str(team_id)

    def venue(self, venue_id) -> str | None:
        if venue_id is None:
            return None
        self._venues.add(venue_id)
        return str(venue_id)

    def file(self, upload) -> dict | None:
        return present_upload(upload, self.request)

    # -------------------------------------------------------------- answer --

    def answer(self, status: int = 200, **data) -> Response:
        teams = self._team_cards()  # teams mention their captain, venues their owner
        venues = self._venue_cards()
        users = self._user_cards()
        included = {"users": users, "teams": teams, "venues": venues}
        return Response({**data, "included": {k: v for k, v in included.items() if v}}, status=status)

    # --------------------------------------------------------------- people --

    def _user_cards(self) -> list[dict]:
        if not self._users:
            return []
        ids = self._users
        people = (
            User.objects.filter(id__in=ids)
            .select_related("city", "district", "avatar", "stats", "membership")
            .annotate(
                n_followers=_count(Follow.objects.filter(state=FollowState.ACCEPTED), "followed"),
                n_following=_count(Follow.objects.filter(state=FollowState.ACCEPTED), "follower"),
                n_posts=_count(_posts(), "author"),
            )
        )
        links = self._links(ids)
        from realtime.presence import online_among

        online = online_among(ids)
        return [self._user_card(u, links, online) for u in people]

    def _links(self, ids) -> dict:
        """How the viewer stands with each of these people."""
        if self.viewer is None:
            return {"mine": {}, "theirs": set(), "blocked": set()}
        me = self.viewer.id
        return {
            "mine": dict(
                Follow.objects.filter(follower_id=me, followed_id__in=ids).values_list("followed_id", "state")
            ),
            "theirs": set(
                Follow.objects.filter(
                    followed_id=me, follower_id__in=ids, state=FollowState.ACCEPTED
                ).values_list("follower_id", flat=True)
            ),
            "blocked": set(
                Block.objects.filter(blocker_id=me, blocked_id__in=ids).values_list("blocked_id", flat=True)
            ),
        }

    def _user_card(self, u: User, links: dict, online: set) -> dict:
        own = self.viewer is not None and self.viewer.id == u.id
        gone = u.deleted_at is not None
        membership = getattr(u, "membership", None)
        return {
            "id": str(u.id),
            "name": u.name,
            "name_en": u.name_en,
            "username": u.username or "",
            "bio": u.bio,
            "city": place(u.city),
            "district": place(u.district),
            "position": u.position,
            "foot": u.foot,
            "level": u.level,
            "role": u.role,
            "number": u.number,
            "verified": u.verified,
            "looking_for_team": u.looking_for_team,
            "team_id": str(membership.team_id) if membership else None,
            "avatar": present_upload(u.avatar, self.request),
            "followers": u.n_followers,
            "following": u.n_following,
            "posts": u.n_posts,
            "joined": u.created_at,
            "private": u.private_account,
            "gone": gone,
            "online": str(u.id) in online and (u.show_online or own),
            "stats": present_stats(u) if (u.show_stats or own) and not gone else None,
            "i_follow": links["mine"].get(u.id, "none"),
            "follows_me": u.id in links["theirs"],
            "blocked": u.id in links["blocked"],
        }

    # ---------------------------------------------------- teams and pitches --

    def _team_cards(self) -> list[dict]:
        if not self._teams:
            return []
        from teams.models import Team
        from teams.present import present_team

        rows = Team.objects.filter(id__in=self._teams).select_related("city", "crest", "cover")
        return [present_team(t, self) for t in rows.prefetch_related("members")]

    def _venue_cards(self) -> list[dict]:
        if not self._venues:
            return []
        from venues.present import present_venue, venue_rows

        return [present_venue(v, self) for v in venue_rows(self.viewer).filter(id__in=self._venues)]


def _posts():
    from social.models import Post

    return Post.objects.filter(removed_at__isnull=True)


def _count(rows, column: str):
    """COUNT(*) of the rows whose `column` is this person."""
    counted = rows.filter(**{column: OuterRef("pk")}).order_by().values(column).annotate(n=Count("pk"))
    return Coalesce(Subquery(counted.values("n")), 0)


def present_stats(u: User) -> dict:
    s = getattr(u, "stats", None)
    numbers = card_numbers(u, s)
    if s is None:
        return {**numbers, "matches": 0}
    return {
        **numbers,
        "matches": s.matches,
        "goals": s.goals,
        "assists": s.assists,
        "mvp": s.mvp,
        "wins": s.wins,
        "draws": s.draws,
        "losses": s.losses,
        "clean_sheets": s.clean_sheets,
        "rating": round(s.rating, 1),
        "form": s.form,
        "goals_by_month": s.goals_by_month,
    }
