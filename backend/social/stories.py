"""Stories: seen by everyone the author allows, gone after a day."""

from collections import OrderedDict

from django.db.models import Count, Exists, OuterRef, Q, Value
from django.utils import timezone

from accounts.models import Follow, FollowState, User
from accounts.social_graph import hidden_from
from core.bundle import Bundle
from core.errors import ApiError, forbidden
from social.models import Story, StoryKind, StoryView
from social.service import STORY_LIFE
from uploads import service as uploads
from uploads.models import UploadKind

MOST_PER_DAY = 20


def groups(viewer: User | None, bundle: Bundle) -> list[dict]:
    """Stories of the last day by person: mine, then people I follow, then
    others; inside each, unseen ones first."""
    since = timezone.now() - STORY_LIFE
    rows = Story.objects.filter(created_at__gt=since, author__is_active=True).select_related("media")
    friends: set = set()
    if viewer:
        friends = set(
            Follow.objects.filter(follower=viewer, state=FollowState.ACCEPTED).values_list(
                "followed_id", flat=True
            )
        )
        rows = rows.filter(Q(author__private_account=False) | Q(author=viewer) | Q(author_id__in=friends))
        rows = rows.exclude(author_id__in=hidden_from(viewer))
        rows = rows.annotate(seen=Exists(StoryView.objects.filter(story=OuterRef("pk"), user=viewer)))
    else:
        rows = rows.filter(author__private_account=False).annotate(seen=Value(False))
    rows = rows.annotate(viewers=Count("views"))

    people: OrderedDict = OrderedDict()
    for s in rows.order_by("id"):
        people.setdefault(s.author_id, []).append(s)

    def rank(item):
        author_id, stories = item
        mine = viewer is not None and author_id == viewer.id
        seen = all(s.seen for s in stories)
        return (not mine, seen, author_id not in friends, -stories[-1].created_at.timestamp())

    playing = _playing_now(people.keys())
    return [
        {
            "user_id": bundle.user(author_id),
            "seen": all(s.seen for s in stories),
            "live": author_id in playing,
            "items": [present_story(s, bundle) for s in stories],
        }
        for author_id, stories in sorted(people.items(), key=rank)[:60]
    ]


def _playing_now(user_ids) -> set:
    """People in a match this minute get the "live" ring."""
    from datetime import timedelta

    from matches.models import MatchPlayer, MatchState

    now = timezone.now()
    rows = MatchPlayer.objects.filter(
        user_id__in=list(user_ids),
        match__state=MatchState.CONFIRMED,
        match__start__lte=now,
        match__start__gt=now - timedelta(hours=2),
    ).select_related("match")
    return {r.user_id for r in rows if r.match.end > now}


def present_story(s: Story, bundle: Bundle) -> dict:
    mine = bundle.viewer is not None and s.author_id == bundle.viewer.id
    return {
        "id": str(s.id),
        "kind": s.kind,
        "at": s.created_at,
        "caption": s.caption,
        "art": s.art,
        "score_line": s.score_line,
        "media": bundle.file(s.media),
        "viewers": getattr(s, "viewers", 0) if mine else None,
    }


def add(user: User, form: dict) -> Story:
    since = timezone.now() - STORY_LIFE
    if user.stories.filter(created_at__gt=since).count() >= MOST_PER_DAY:
        raise ApiError("too_many_stories", "That is enough for one day.", 429)
    media = uploads.mine(user, form.get("media_id"), UploadKind.IMAGE)
    if form["kind"] == StoryKind.PHOTO and media is None:
        raise ApiError("invalid", "The picture is missing.")
    return Story.objects.create(
        author=user,
        kind=form["kind"],
        caption=form["caption"].strip(),
        art=form["art"],
        score_line=form["score_line"].strip(),
        media=media,
    )


def seen(user: User, author_id) -> None:
    since = timezone.now() - STORY_LIFE
    ids = Story.objects.filter(author_id=author_id, created_at__gt=since).values_list("id", flat=True)
    StoryView.objects.bulk_create([StoryView(story_id=i, user=user) for i in ids], ignore_conflicts=True)


def delete(story: Story, user: User) -> None:
    if story.author_id != user.id and not user.is_staff:
        raise forbidden()
    story.delete()
