from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import F, Q

from accounts.models import User
from core.models import Base
from core.text import normalize
from teams.models import Team
from venues.models import Venue


class TournamentState(models.TextChoices):
    REGISTRATION = "registration", "التسجيل مفتوح"
    ONGOING = "ongoing", "جارية"
    FINISHED = "finished", "انتهت"
    CANCELLED = "cancelled", "ملغاة"


class Tournament(Base):
    """A single round-robin: every team meets every other team once.

    No money is invented: if the entry fees cannot cover the prize, the
    organiser's wallet puts in the difference (`deposit`) when the tournament
    is created. At the end the prize goes to the champion's captain and what is
    left goes back to the organiser."""

    name_ar = models.CharField("الاسم بالعربية", max_length=40)
    name_en = models.CharField("الاسم بالإنجليزية", max_length=40)
    organizer = models.ForeignKey(User, models.PROTECT, related_name="tournaments", verbose_name="المنظّم")
    state = models.CharField(
        "الحالة", max_length=12, choices=TournamentState, default=TournamentState.REGISTRATION
    )
    first_day = models.DateField("أول يوم")
    last_day = models.DateField("آخر يوم")
    max_teams = models.PositiveSmallIntegerField(
        "عدد الفرق", validators=[MinValueValidator(3), MaxValueValidator(16)]
    )
    fee = models.PositiveIntegerField("رسوم الفريق (د.ل)", default=0)
    prize = models.PositiveIntegerField("الجائزة (د.ل)", default=0)
    deposit = models.PositiveIntegerField("ضمان المنظّم (د.ل)", default=0)
    about_ar = models.CharField("نبذة", max_length=400, blank=True)
    about_en = models.CharField("نبذة بالإنجليزية", max_length=400, blank=True)
    venue = models.ForeignKey(
        Venue, models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="الملعب"
    )
    champion = models.ForeignKey(
        Team, models.SET_NULL, null=True, blank=True, related_name="titles", verbose_name="البطل"
    )
    search_text = models.TextField(editable=False, default="")

    class Meta:
        verbose_name = "بطولة"
        verbose_name_plural = "البطولات"
        ordering = ["-first_day"]

    def __str__(self):
        return self.name_ar

    def save(self, *args, **kwargs):
        self.search_text = normalize(self.name_ar, self.name_en)
        super().save(*args, **kwargs)


class Entry(models.Model):
    """A team in a tournament, and who paid its fee (the refund goes to them)."""

    tournament = models.ForeignKey(Tournament, models.CASCADE, related_name="entries")
    team = models.ForeignKey(Team, models.PROTECT, related_name="entries", verbose_name="الفريق")
    paid_by = models.ForeignKey(User, models.PROTECT, related_name="+", verbose_name="دفع الرسوم")
    fee = models.PositiveIntegerField("الرسوم المدفوعة", default=0)
    position = models.PositiveSmallIntegerField(default=0)

    class Meta:
        verbose_name = "فريق مسجّل"
        verbose_name_plural = "الفرق المسجّلة"
        ordering = ["position", "id"]
        constraints = [models.UniqueConstraint(fields=["tournament", "team"], name="team_enters_once")]


class Fixture(Base):
    tournament = models.ForeignKey(Tournament, models.CASCADE, related_name="fixtures")
    round = models.PositiveSmallIntegerField("الجولة")
    team_a = models.ForeignKey(Team, models.PROTECT, related_name="+", verbose_name="الفريق الأول")
    team_b = models.ForeignKey(Team, models.PROTECT, related_name="+", verbose_name="الفريق الثاني")
    at = models.DateTimeField("الموعد")
    venue = models.ForeignKey(Venue, models.SET_NULL, null=True, blank=True, related_name="+")
    score_a = models.PositiveSmallIntegerField("أهداف الأول", null=True, blank=True)
    score_b = models.PositiveSmallIntegerField("أهداف الثاني", null=True, blank=True)

    class Meta:
        verbose_name = "مباراة بطولة"
        verbose_name_plural = "مباريات البطولات"
        ordering = ["round", "at", "id"]
        constraints = [
            models.CheckConstraint(condition=~Q(team_a=F("team_b")), name="fixture_two_teams"),
            models.CheckConstraint(
                condition=Q(score_a__isnull=True, score_b__isnull=True)
                | Q(score_a__isnull=False, score_b__isnull=False),
                name="fixture_both_scores_or_none",
            ),
        ]

    @property
    def played(self):
        return self.score_a is not None and self.score_b is not None


class FixtureGoals(models.Model):
    """How many a player scored in one fixture."""

    fixture = models.ForeignKey(Fixture, models.CASCADE, related_name="goals")
    team = models.ForeignKey(Team, models.PROTECT, related_name="+")
    player = models.ForeignKey(User, models.PROTECT, related_name="tournament_goals")
    count = models.PositiveSmallIntegerField(validators=[MinValueValidator(1)])

    class Meta:
        verbose_name = "أهداف لاعب"
        verbose_name_plural = "أهداف اللاعبين"
        constraints = [
            models.UniqueConstraint(fields=["fixture", "player"], name="fixture_scorer_once"),
            models.CheckConstraint(condition=Q(count__gte=1), name="fixture_goals_positive"),
        ]
