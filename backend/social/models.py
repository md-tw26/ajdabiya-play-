"""Posts, what hangs on them (polls, "player wanted", results), comments and
stories. Likes, votes and saves are rows with a uniqueness rule, so pressing a
button twice can never count twice."""

from django.db import models
from django.utils import timezone

from accounts.models import Position, User
from core.models import Base
from core.text import normalize


class PostKind(models.TextChoices):
    TEXT = "text", "نص"
    IMAGE = "image", "صورة"
    RECRUIT = "recruit", "لاعب مطلوب"
    RESULT = "result", "نتيجة"
    POLL = "poll", "استطلاع"
    HIGHLIGHT = "highlight", "مقطع"


class Post(Base):
    author = models.ForeignKey(User, models.CASCADE, related_name="posts", verbose_name="الكاتب")
    kind = models.CharField("النوع", max_length=9, choices=PostKind, default=PostKind.TEXT)
    text = models.TextField("النص", blank=True, max_length=2000)
    media = models.ForeignKey(
        "uploads.Upload", models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="الصورة"
    )
    art = models.PositiveSmallIntegerField("رسمة بديلة", default=0)  # drawn picture when no file was sent
    poll_ends_at = models.DateTimeField("نهاية الاستطلاع", null=True, blank=True)
    edited_at = models.DateTimeField("آخر تعديل", null=True, blank=True)
    removed_at = models.DateTimeField("أُزيل في", null=True, blank=True)
    search_text = models.TextField(editable=False, default="")

    class Meta:
        verbose_name = "منشور"
        verbose_name_plural = "المنشورات"
        ordering = ["-id"]
        indexes = [
            models.Index(fields=["author", "-id"]),
            models.Index(fields=["kind", "-id"]),
        ]

    def __str__(self):
        return self.text[:60] or self.get_kind_display()

    def save(self, *args, **kwargs):
        self.search_text = normalize(self.text)
        super().save(*args, **kwargs)


class PostTag(models.Model):
    post = models.ForeignKey(Post, models.CASCADE, related_name="tags")
    tag = models.CharField(max_length=80)  # as typed, for showing
    key = models.CharField(max_length=80)  # folded, for matching
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        constraints = [models.UniqueConstraint(fields=["post", "key"], name="tag_once_per_post")]
        indexes = [models.Index(fields=["key", "created_at"])]


class PollOption(models.Model):
    post = models.ForeignKey(Post, models.CASCADE, related_name="options")
    position = models.PositiveSmallIntegerField()
    text = models.CharField(max_length=80)

    class Meta:
        ordering = ["position"]


class PollVote(models.Model):
    post = models.ForeignKey(Post, models.CASCADE, related_name="votes")
    option = models.ForeignKey(PollOption, models.CASCADE, related_name="votes")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")

    class Meta:
        constraints = [models.UniqueConstraint(fields=["post", "user"], name="one_vote_per_poll")]


class Recruit(models.Model):
    """The "player wanted" card on a post."""

    post = models.OneToOneField(Post, models.CASCADE, primary_key=True, related_name="recruit")
    position = models.CharField(max_length=3, choices=Position)
    spots = models.PositiveSmallIntegerField()
    at = models.DateTimeField()
    venue = models.ForeignKey("venues.Venue", models.CASCADE, related_name="+")
    price = models.PositiveIntegerField(default=0)


class Answer(models.TextChoices):
    PENDING = "pending", "بانتظار الرد"
    ACCEPTED = "accepted", "مقبول"
    DECLINED = "declined", "مرفوض"


class RecruitRequest(Base):
    recruit = models.ForeignKey(Recruit, models.CASCADE, related_name="requests")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")
    state = models.CharField(max_length=8, choices=Answer, default=Answer.PENDING)

    class Meta:
        constraints = [models.UniqueConstraint(fields=["recruit", "user"], name="recruit_request_once")]


class PostResult(models.Model):
    """The score card on a post. Names are kept as text, so a street team
    without an account can be written in too."""

    post = models.OneToOneField(Post, models.CASCADE, primary_key=True, related_name="result")
    team_a = models.CharField(max_length=40)
    team_b = models.CharField(max_length=40)
    score_a = models.PositiveSmallIntegerField()
    score_b = models.PositiveSmallIntegerField()
    mvp = models.ForeignKey(User, models.SET_NULL, null=True, related_name="+")
    venue = models.ForeignKey("venues.Venue", models.SET_NULL, null=True, related_name="+")


class _Mark(models.Model):
    post = models.ForeignKey(Post, models.CASCADE, related_name="%(class)ss")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        abstract = True
        constraints = [models.UniqueConstraint(fields=["post", "user"], name="%(class)s_once")]


class PostLike(_Mark):
    pass


class PostSave(_Mark):
    pass


class PostHide(_Mark):
    pass


class PostShare(models.Model):
    post = models.ForeignKey(Post, models.CASCADE, related_name="shares")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")
    created_at = models.DateTimeField(default=timezone.now)


class Comment(Base):
    post = models.ForeignKey(Post, models.CASCADE, related_name="comments", verbose_name="المنشور")
    author = models.ForeignKey(User, models.CASCADE, related_name="comments", verbose_name="الكاتب")
    parent = models.ForeignKey("self", models.CASCADE, null=True, blank=True, related_name="replies")
    text = models.TextField("النص", max_length=1000)

    class Meta:
        verbose_name = "تعليق"
        verbose_name_plural = "التعليقات"
        ordering = ["id"]
        indexes = [models.Index(fields=["post", "id"])]

    def __str__(self):
        return self.text[:60]


class CommentLike(models.Model):
    comment = models.ForeignKey(Comment, models.CASCADE, related_name="likes")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")

    class Meta:
        constraints = [models.UniqueConstraint(fields=["comment", "user"], name="comment_like_once")]


class StoryKind(models.TextChoices):
    PITCH = "pitch", "ملعب"
    GRADIENT = "gradient", "لون"
    SCORE = "score", "نتيجة"
    PHOTO = "photo", "صورة"


class Story(Base):
    author = models.ForeignKey(User, models.CASCADE, related_name="stories", verbose_name="صاحب القصة")
    kind = models.CharField("النوع", max_length=8, choices=StoryKind)
    caption = models.CharField("التعليق", max_length=140, blank=True)
    art = models.PositiveSmallIntegerField(default=0)
    score_line = models.CharField(max_length=120, blank=True)
    media = models.ForeignKey("uploads.Upload", models.SET_NULL, null=True, blank=True, related_name="+")

    class Meta:
        verbose_name = "قصة"
        verbose_name_plural = "القصص"
        ordering = ["id"]
        indexes = [models.Index(fields=["created_at"])]


class StoryView(models.Model):
    story = models.ForeignKey(Story, models.CASCADE, related_name="views")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")
    at = models.DateTimeField(default=timezone.now)

    class Meta:
        constraints = [models.UniqueConstraint(fields=["story", "user"], name="story_view_once")]
