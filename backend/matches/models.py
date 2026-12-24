from datetime import timedelta

from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import F, Q
from django.utils import timezone

from accounts.models import Level, User
from core.models import Base
from teams.models import Team
from venues.models import Venue


class MatchKind(models.TextChoices):
    OPEN = "open", "مفتوحة"
    FRIENDLY = "friendly", "ودية"
    CHALLENGE = "challenge", "تحدٍّ"


class MatchState(models.TextChoices):
    OPEN = "open", "مفتوحة"
    CONFIRMED = "confirmed", "مؤكدة"
    FINISHED = "finished", "انتهت"
    CANCELLED = "cancelled", "ملغاة"


class Side(models.TextChoices):
    A = "a", "الأول"
    B = "b", "الثاني"


class Match(Base):
    kind = models.CharField("النوع", max_length=9, choices=MatchKind, default=MatchKind.OPEN)
    start = models.DateTimeField("الموعد", db_index=True)
    minutes = models.PositiveSmallIntegerField("المدة", default=60)
    venue = models.ForeignKey(  # empty while two captains are still agreeing on it
        Venue, models.PROTECT, null=True, blank=True, related_name="matches", verbose_name="الملعب"
    )
    created_by = models.ForeignKey(
        User, models.PROTECT, related_name="matches_created", verbose_name="المنظّم"
    )
    players_needed = models.PositiveSmallIntegerField("عدد اللاعبين")
    cost_per_player = models.PositiveIntegerField("حصة اللاعب (د.ل)", default=0)
    level = models.CharField("المستوى", max_length=12, choices=Level, default=Level.INTERMEDIATE)
    note = models.CharField("ملاحظة", max_length=140, blank=True)
    team_a = models.ForeignKey(
        Team, models.PROTECT, null=True, blank=True, related_name="+", verbose_name="الفريق الأول"
    )
    team_b = models.ForeignKey(
        Team, models.PROTECT, null=True, blank=True, related_name="+", verbose_name="الفريق الثاني"
    )
    state = models.CharField("الحالة", max_length=9, choices=MatchState, default=MatchState.OPEN)
    booking = models.OneToOneField(
        "bookings.Booking",
        models.SET_NULL,
        null=True,
        blank=True,
        related_name="match",
        verbose_name="الحجز",
    )
    # The result: one side enters it, the other confirms, then it counts.
    score_a = models.PositiveSmallIntegerField("أهداف الأول", null=True, blank=True)
    score_b = models.PositiveSmallIntegerField("أهداف الثاني", null=True, blank=True)
    mvp = models.ForeignKey(
        User, models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="نجم المباراة"
    )
    result_by = models.ForeignKey(
        User, models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="أدخل النتيجة"
    )
    result_at = models.DateTimeField(null=True, blank=True)
    result_confirmed_at = models.DateTimeField("اعتُمدت في", null=True, blank=True)
    disputes = models.PositiveSmallIntegerField("مرات الاعتراض", default=0)
    reminded = models.BooleanField(default=False, editable=False)

    class Meta:
        verbose_name = "مباراة"
        verbose_name_plural = "المباريات"
        ordering = ["-start"]
        constraints = [
            models.CheckConstraint(
                condition=Q(team_a__isnull=True) | Q(team_b__isnull=True) | ~Q(team_a=F("team_b")),
                name="match_two_different_teams",
            ),
            models.CheckConstraint(
                condition=Q(score_a__isnull=True, score_b__isnull=True)
                | Q(score_a__isnull=False, score_b__isnull=False),
                name="match_both_scores_or_none",
            ),
        ]

    def __str__(self):
        return f"{self.get_kind_display()} · {self.venue} · {timezone.localtime(self.start):%d/%m %H:%M}"

    @property
    def end(self):
        return self.start + timedelta(minutes=self.minutes)

    @property
    def is_over(self):
        done = self.state in (MatchState.FINISHED, MatchState.CANCELLED)
        return done or self.end <= timezone.now()


class MatchPlayer(models.Model):
    match = models.ForeignKey(Match, models.CASCADE, related_name="players")
    user = models.ForeignKey(User, models.CASCADE, related_name="match_places", verbose_name="اللاعب")
    side = models.CharField("الطرف", max_length=1, choices=Side, blank=True)
    goals = models.PositiveSmallIntegerField("أهداف", default=0)
    assists = models.PositiveSmallIntegerField("تمريرات حاسمة", default=0)
    joined_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "لاعب في مباراة"
        verbose_name_plural = "لاعبو المباريات"
        ordering = ["joined_at", "id"]
        constraints = [models.UniqueConstraint(fields=["match", "user"], name="one_place_per_match")]


class PlayerRating(models.Model):
    """A player's mark for someone they played with, once per match."""

    match = models.ForeignKey(Match, models.CASCADE, related_name="ratings")
    rater = models.ForeignKey(User, models.CASCADE, related_name="+")
    player = models.ForeignKey(User, models.CASCADE, related_name="ratings_received")
    score = models.PositiveSmallIntegerField(validators=[MinValueValidator(1), MaxValueValidator(10)])
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "تقييم لاعب"
        verbose_name_plural = "تقييمات اللاعبين"
        constraints = [
            models.UniqueConstraint(fields=["match", "rater", "player"], name="rate_once"),
            models.CheckConstraint(condition=Q(score__gte=1, score__lte=10), name="rating_1_to_10"),
            models.CheckConstraint(condition=~Q(rater=F("player")), name="no_self_rating"),
        ]


class ChallengeState(models.TextChoices):
    PENDING = "pending", "بانتظار الرد"
    ACCEPTED = "accepted", "مقبول"
    DECLINED = "declined", "مرفوض"
    COUNTERED = "countered", "اقتُرح وقت آخر"


class Challenge(Base):
    from_team = models.ForeignKey(
        Team, models.CASCADE, related_name="challenges_sent", verbose_name="من فريق"
    )
    to_team = models.ForeignKey(
        Team, models.CASCADE, related_name="challenges_received", verbose_name="إلى فريق"
    )
    sent_by = models.ForeignKey(User, models.SET_NULL, null=True, related_name="+", verbose_name="أرسله")
    at = models.DateTimeField("الموعد المقترح")
    venue = models.ForeignKey(
        Venue, models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="الملعب"
    )
    message = models.CharField("الرسالة", max_length=200, blank=True)
    state = models.CharField("الحالة", max_length=9, choices=ChallengeState, default=ChallengeState.PENDING)
    answers = models.ForeignKey("self", models.SET_NULL, null=True, blank=True, related_name="counters")
    match = models.OneToOneField(Match, models.SET_NULL, null=True, blank=True, related_name="challenge")
    answered_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        verbose_name = "تحدٍّ"
        verbose_name_plural = "التحديات"
        ordering = ["-id"]
        constraints = [
            models.CheckConstraint(condition=~Q(from_team=F("to_team")), name="challenge_another_team"),
            models.UniqueConstraint(
                fields=["from_team", "to_team"], condition=Q(state="pending"), name="one_open_challenge"
            ),
        ]
