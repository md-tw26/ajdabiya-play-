from datetime import timedelta

from django.db.models import Count, Exists, OuterRef, Value
from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny, IsAuthenticatedOrReadOnly
from rest_framework.response import Response

from accounts.models import Position, User
from accounts.social_graph import hidden_from, may_see_posts_of
from core.bundle import Bundle
from core.errors import not_found
from core.forms import AnswerIn, read
from core.paging import page
from core.text import normalize
from core.throttles import UserBurst, WriteRate
from social import service, stories
from social.feed import home, present_posts, tags, visible_posts
from social.models import Comment, CommentLike, PostKind, Story, StoryKind


def _viewer(request) -> User | None:
    return request.user if request.user.is_authenticated else None


class RecruitIn(serializers.Serializer):
    position = serializers.ChoiceField(Position)
    spots = serializers.IntegerField(min_value=1, max_value=21)
    at = serializers.DateTimeField()
    venue_id = serializers.UUIDField()
    price = serializers.IntegerField(min_value=0, max_value=1000)


class ResultCardIn(serializers.Serializer):
    team_a = serializers.CharField(max_length=40)
    team_b = serializers.CharField(max_length=40)
    score_a = serializers.IntegerField(min_value=0, max_value=99)
    score_b = serializers.IntegerField(min_value=0, max_value=99)
    mvp_id = serializers.UUIDField(required=False, allow_null=True)
    venue_id = serializers.UUIDField(required=False, allow_null=True)


class PostIn(serializers.Serializer):
    kind = serializers.ChoiceField(PostKind)
    text = serializers.CharField(max_length=2000, allow_blank=True, default="")
    media_id = serializers.UUIDField(required=False, allow_null=True)
    art = serializers.IntegerField(min_value=0, max_value=50, default=0)
    poll_options = serializers.ListField(
        child=serializers.CharField(max_length=80, allow_blank=True), max_length=4, required=False
    )
    poll_days = serializers.IntegerField(min_value=1, max_value=14, default=1)
    recruit = RecruitIn(required=False)
    result = ResultCardIn(required=False)


@extend_schema(methods=["POST"], request=PostIn)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticatedOrReadOnly])
@throttle_classes([UserBurst, WriteRate])
def posts(request):
    """The home feed, newest first, or a new post.

    `filter` is all, following, recruit, results or polls; `cursor` asks for
    the next page."""
    bundle = Bundle(request)
    if request.method == "POST":
        made = service.publish(request.user, read(request, PostIn))
        return bundle.answer(201, post=_one(request, made.id, bundle))
    rows, following = page(request, home(_viewer(request), request.query_params.get("filter", "all")))
    return bundle.answer(posts=present_posts(rows, bundle), next=following)


def _one(request, post_id, bundle) -> dict:
    row = visible_posts(_viewer(request)).filter(id=post_id).first()
    if row is None:
        raise not_found("post")
    return present_posts([row], bundle)[0]


class TextIn(serializers.Serializer):
    text = serializers.CharField(max_length=2000, allow_blank=True)


@extend_schema(methods=["PATCH"], request=TextIn)
@api_view(["GET", "PATCH", "DELETE"])
@permission_classes([IsAuthenticatedOrReadOnly])
def post(request, post_id):
    """One post. Its author can change its text or delete it."""
    if request.method == "DELETE":
        service.delete(service.find(post_id, _viewer(request)), request.user)
        return Response(status=204)
    if request.method == "PATCH":
        service.edit(service.find(post_id, request.user), request.user, read(request, TextIn)["text"])
    bundle = Bundle(request)
    return bundle.answer(post=_one(request, post_id, bundle))


@api_view(["PUT", "DELETE"])
def mark(request, post_id, what):
    """Likes, saves or hides a post (PUT), or takes it back (DELETE)."""
    service.mark(service.find(post_id, request.user), request.user, what, request.method == "PUT")
    return Response(status=204)


@api_view(["POST"])
@throttle_classes([UserBurst, WriteRate])
def share(request, post_id):
    """Counts one more share."""
    service.share(service.find(post_id, request.user), request.user)
    return Response(status=204)


class VoteIn(serializers.Serializer):
    option_id = serializers.IntegerField()


@extend_schema(request=VoteIn)
@api_view(["POST"])
def vote(request, post_id):
    """Votes in a poll, once."""
    service.vote(service.find(post_id, request.user), request.user, read(request, VoteIn)["option_id"])
    bundle = Bundle(request)
    return bundle.answer(post=_one(request, post_id, bundle))


@api_view(["PUT", "DELETE"])
def join(request, post_id):
    """Asks to fill a "player wanted" place, or takes the request back."""
    service.ask_to_join(service.find(post_id, request.user), request.user, request.method == "PUT")
    bundle = Bundle(request)
    return bundle.answer(post=_one(request, post_id, bundle))


@extend_schema(request=AnswerIn)
@api_view(["POST"])
def answer_join(request, request_id):
    """Accepts or declines a player who answered my "player wanted" post."""
    service.answer_join(request_id, request.user, accept=read(request, AnswerIn)["accept"])
    return Response(status=204)


# ----------------------------------------------------- lists of one kind ----


@api_view(["GET"])
@permission_classes([AllowAny])
def posts_by(request, user_id):
    """One person's posts, newest first."""
    author = User.objects.filter(id=user_id, is_active=True).first()
    if author is None:
        raise not_found("person")
    bundle = Bundle(request)
    if not may_see_posts_of(_viewer(request), author):
        return bundle.answer(posts=[], next=None, private=True)
    rows, following = page(request, visible_posts(_viewer(request)).filter(author=author))
    return bundle.answer(posts=present_posts(rows, bundle), next=following)


@api_view(["GET"])
@permission_classes([AllowAny])
def popular(request):
    """The nine photos and clips people liked most in the last 30 days."""
    bundle = Bundle(request)
    recent = visible_posts(_viewer(request)).filter(
        kind__in=[PostKind.IMAGE, PostKind.HIGHLIGHT], created_at__gt=timezone.now() - timedelta(days=30)
    )
    return bundle.answer(posts=present_posts(list(recent.order_by("-n_likes", "-id")[:9]), bundle))


@api_view(["GET"])
def saved(request):
    """The posts I saved."""
    bundle = Bundle(request)
    rows, following = page(request, visible_posts(request.user).filter(postsaves__user=request.user))
    return bundle.answer(posts=present_posts(rows, bundle), next=following)


@api_view(["GET"])
@permission_classes([AllowAny])
def tagged(request, tag):
    """Posts that use a hashtag."""
    bundle = Bundle(request)
    rows, following = page(request, visible_posts(_viewer(request)).filter(tags__key=normalize(tag)))
    return bundle.answer(posts=present_posts(rows, bundle), next=following)


@api_view(["GET"])
@permission_classes([AllowAny])
def trending(request):
    """The hashtags used most in the last 30 days."""
    return Response({"tags": tags(since=timezone.now() - timedelta(days=30))})


# -------------------------------------------------------------- comments ----


class CommentIn(serializers.Serializer):
    text = serializers.CharField(max_length=1000)
    parent_id = serializers.UUIDField(required=False, allow_null=True, default=None)


def _comments(viewer):
    rows = Comment.objects.filter(author__is_active=True).annotate(n_likes=Count("likes"))
    if viewer is None:
        return rows.annotate(liked=Value(False))
    mine = CommentLike.objects.filter(comment=OuterRef("pk"), user=viewer)
    return rows.annotate(liked=Exists(mine)).exclude(author_id__in=hidden_from(viewer))


def _present_comment(c, bundle) -> dict:
    return {
        "id": str(c.id),
        "post_id": str(c.post_id),
        "author_id": bundle.user(c.author_id),
        "parent_id": str(c.parent_id) if c.parent_id else None,
        "text": c.text,
        "at": c.created_at,
        "likes": c.n_likes,
        "liked": c.liked,
    }


@extend_schema(methods=["POST"], request=CommentIn)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticatedOrReadOnly])
@throttle_classes([UserBurst, WriteRate])
def comments(request, post_id):
    """The comments of a post, or a new one."""
    found = service.find(post_id, _viewer(request))
    bundle = Bundle(request)
    if request.method == "POST":
        form = read(request, CommentIn)
        made = service.comment(found, request.user, form["text"], form["parent_id"])
        row = _comments(request.user).get(id=made.id)
        return bundle.answer(201, comment=_present_comment(row, bundle))
    rows = _comments(_viewer(request)).filter(post=found).order_by("id")[:400]
    return bundle.answer(comments=[_present_comment(c, bundle) for c in rows])


@api_view(["DELETE"])
def comment(request, comment_id):
    """Deletes a comment of mine, or any comment under my own post."""
    row = Comment.objects.select_related("post").filter(id=comment_id).first()
    if row is None:
        raise not_found("comment")
    service.delete_comment(row, request.user)
    return Response(status=204)


@api_view(["PUT", "DELETE"])
def like_comment(request, comment_id):
    """Likes a comment, or takes the like back."""
    row = Comment.objects.filter(id=comment_id).first()
    if row is None:
        raise not_found("comment")
    service.like_comment(row, request.user, request.method == "PUT")
    return Response(status=204)


# --------------------------------------------------------------- stories ----


class StoryIn(serializers.Serializer):
    kind = serializers.ChoiceField(StoryKind)
    caption = serializers.CharField(max_length=140, allow_blank=True, default="")
    art = serializers.IntegerField(min_value=0, max_value=50, default=0)
    score_line = serializers.CharField(max_length=120, allow_blank=True, default="")
    media_id = serializers.UUIDField(required=False, allow_null=True)


@extend_schema(methods=["POST"], request=StoryIn)
@api_view(["GET", "POST"])
@permission_classes([IsAuthenticatedOrReadOnly])
@throttle_classes([UserBurst, WriteRate])
def story_list(request):
    """The stories of the last 24 hours, grouped by person, or a new one."""
    if request.method == "POST":
        stories.add(request.user, read(request, StoryIn))
    bundle = Bundle(request)
    return bundle.answer(groups=stories.groups(_viewer(request), bundle))


@api_view(["DELETE"])
def story(request, story_id):
    """Deletes a story of mine."""
    row = Story.objects.filter(id=story_id).first()
    if row is None:
        raise not_found("story")
    stories.delete(row, request.user)
    return Response(status=204)


@api_view(["PUT"])
def story_seen(request, user_id):
    """Marks someone's stories as seen."""
    stories.seen(request.user, user_id)
    return Response(status=204)
