from django.db import models
from django.db.models import Q

from accounts.models import User
from core.models import Base


class NoticeKind(models.TextChoices):
    LIKE = "like", "إعجاب"
    COMMENT = "comment", "تعليق"
    FOLLOW = "follow", "متابعة"
    MENTION = "mention", "إشارة"
    CHALLENGE = "challenge", "تحدٍّ"
    JOIN = "joinRequest", "طلب انضمام"
    BOOKING = "booking", "حجز"
    MATCH = "match", "مباراة"
    TOURNAMENT = "tournament", "بطولة"
    SYSTEM = "system", "من التطبيق"


class Notification(Base):
    user = models.ForeignKey(User, models.CASCADE, related_name="notifications", verbose_name="المستلم")
    kind = models.CharField("النوع", max_length=11, choices=NoticeKind)
    actor = models.ForeignKey(
        User, models.CASCADE, null=True, blank=True, related_name="+", verbose_name="من"
    )
    text_ar = models.CharField("النص", max_length=240)
    text_en = models.CharField(max_length=240)
    # What it opens: "post" + id, "match" + id, "teamRequest" + id, …
    ref_type = models.CharField(max_length=16, blank=True)
    ref = models.CharField(max_length=40, blank=True)
    actionable = models.BooleanField(default=False)  # shows accept / decline
    accepted = models.BooleanField(null=True, blank=True)  # how it was answered
    read_at = models.DateTimeField("قُرئ في", null=True, blank=True)

    class Meta:
        verbose_name = "إشعار"
        verbose_name_plural = "الإشعارات"
        ordering = ["-id"]
        indexes = [
            models.Index(fields=["user", "-id"]),
            models.Index(fields=["user"], condition=Q(read_at__isnull=True), name="unread_notices"),
            models.Index(fields=["ref_type", "ref"]),
        ]

    def __str__(self):
        return self.text_ar
