from django.contrib.postgres.fields import ArrayField
from django.db import models
from django.db.models import Q
from django.utils import timezone

from accounts.models import Position, User
from core.models import Base, City
from core.text import normalize
from social.models import Answer


class Team(Base):
    name_ar = models.CharField("الاسم بالعربية", max_length=24)
    name_en = models.CharField("الاسم بالإنجليزية", max_length=24)
    short_name = models.CharField("الاختصار", max_length=4)
    color = models.BigIntegerField("اللون", default=0xFF1565C0)  # ARGB, as the app draws it
    crest = models.ForeignKey(
        "uploads.Upload", models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="الشعار"
    )
    cover = models.ForeignKey(
        "uploads.Upload", models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="الغلاف"
    )
    bio = models.CharField("نبذة", max_length=200, blank=True)
    city = models.ForeignKey(City, models.PROTECT, null=True, verbose_name="المدينة")
    recruiting = models.BooleanField("يبحث عن لاعبين", default=False)
    needs = ArrayField(models.CharField(max_length=3, choices=Position), default=list, blank=True)
    # The record, updated when a result is confirmed (matches/results.py).
    wins = models.PositiveIntegerField("فوز", default=0)
    draws = models.PositiveIntegerField("تعادل", default=0)
    losses = models.PositiveIntegerField("خسارة", default=0)
    goals_for = models.PositiveIntegerField("له", default=0)
    goals_against = models.PositiveIntegerField("عليه", default=0)
    closed_at = models.DateTimeField("حُلّ في", null=True, blank=True)
    search_text = models.TextField(editable=False, default="")

    class Meta:
        verbose_name = "فريق"
        verbose_name_plural = "الفرق"
        ordering = ["-wins", "name_ar"]

    def __str__(self):
        return self.name_ar

    def save(self, *args, **kwargs):
        self.search_text = normalize(self.name_ar, self.name_en, self.short_name)
        super().save(*args, **kwargs)


class TeamRole(models.TextChoices):
    CAPTAIN = "captain", "قائد"
    VICE = "vice", "نائب"
    PLAYER = "player", "لاعب"


class TeamMember(models.Model):
    """A player is in one team at a time; a team has one captain and at most
    one vice captain, and no two players share a shirt number."""

    team = models.ForeignKey(Team, models.CASCADE, related_name="members", verbose_name="الفريق")
    user = models.OneToOneField(User, models.CASCADE, related_name="membership", verbose_name="اللاعب")
    role = models.CharField("الدور", max_length=7, choices=TeamRole, default=TeamRole.PLAYER)
    number = models.PositiveSmallIntegerField("الرقم")
    joined_at = models.DateTimeField("انضم في", default=timezone.now)

    class Meta:
        verbose_name = "عضو فريق"
        verbose_name_plural = "أعضاء الفرق"
        ordering = ["joined_at", "id"]
        constraints = [
            models.UniqueConstraint(fields=["team"], condition=Q(role="captain"), name="one_captain"),
            models.UniqueConstraint(fields=["team"], condition=Q(role="vice"), name="one_vice_captain"),
            models.UniqueConstraint(
                fields=["team", "number"], name="shirt_number_once", deferrable=models.Deferrable.DEFERRED
            ),
        ]


class TeamRequest(Base):
    """A player asking to join, or (invite) a team asking a player."""

    team = models.ForeignKey(Team, models.CASCADE, related_name="requests", verbose_name="الفريق")
    user = models.ForeignKey(User, models.CASCADE, related_name="team_requests", verbose_name="اللاعب")
    invite = models.BooleanField("دعوة من الفريق", default=False)
    message = models.CharField("الرسالة", max_length=200, blank=True)
    state = models.CharField("الحالة", max_length=8, choices=Answer, default=Answer.PENDING)
    answered_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        verbose_name = "طلب انضمام"
        verbose_name_plural = "طلبات الانضمام"
        ordering = ["-id"]
        constraints = [
            models.UniqueConstraint(
                fields=["team", "user", "invite"], condition=Q(state="pending"), name="one_open_request"
            ),
        ]
