from django.db import models
from django.db.models import Q
from django.utils import timezone

from accounts.models import User
from core.ids import uuid7
from core.models import Base


class ThreadKind(models.TextChoices):
    DIRECT = "direct", "خاصة"
    TEAM = "team", "فريق"
    MATCH = "match", "مباراة"
    SYSTEM = "system", "فريق الدعم"


class Thread(Base):
    kind = models.CharField("النوع", max_length=6, choices=ThreadKind)
    title_ar = models.CharField("العنوان", max_length=80, blank=True)
    title_en = models.CharField(max_length=80, blank=True)
    team = models.OneToOneField("teams.Team", models.CASCADE, null=True, blank=True, related_name="thread")
    match = models.OneToOneField(
        "matches.Match", models.CASCADE, null=True, blank=True, related_name="thread"
    )
    # Both people's ids in a fixed order: two people have one private thread.
    pair = models.CharField(max_length=73, unique=True, null=True, blank=True, editable=False)
    last_message = models.ForeignKey("Message", models.SET_NULL, null=True, blank=True, related_name="+")

    class Meta:
        verbose_name = "محادثة"
        verbose_name_plural = "المحادثات"
        ordering = ["-last_message"]

    def __str__(self):
        return self.title_ar or self.get_kind_display()


class Participant(models.Model):
    """One person's side of a thread. "Read up to" and "delivered up to" are
    message ids; ids sort by time, so everything up to them is covered."""

    thread = models.ForeignKey(Thread, models.CASCADE, related_name="people")
    user = models.ForeignKey(User, models.CASCADE, related_name="threads", verbose_name="المستخدم")
    read_to = models.UUIDField(null=True, blank=True)
    delivered_to = models.UUIDField(null=True, blank=True)
    muted = models.BooleanField("مكتومة", default=False)
    pinned = models.BooleanField("مثبّتة", default=False)
    request = models.BooleanField("طلب مراسلة", default=False)
    marked_unread = models.BooleanField(default=False)
    cleared_to = models.UUIDField(null=True, blank=True)  # "delete chat" hides everything up to here
    left_at = models.DateTimeField("غادر في", null=True, blank=True)
    joined_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "مشارك"
        verbose_name_plural = "المشاركون"
        constraints = [models.UniqueConstraint(fields=["thread", "user"], name="in_thread_once")]
        indexes = [models.Index(fields=["user", "left_at"])]


class MessageKind(models.TextChoices):
    TEXT = "text", "نص"
    IMAGE = "image", "صورة"
    LOCATION = "location", "موقع"
    MATCH = "matchInvite", "دعوة مباراة"
    POST = "post", "منشور"
    SYSTEM = "system", "تنبيه"


class Message(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid7, editable=False)
    thread = models.ForeignKey(Thread, models.CASCADE, related_name="messages", verbose_name="المحادثة")
    sender = models.ForeignKey(
        User, models.CASCADE, null=True, blank=True, related_name="+", verbose_name="المرسل"
    )
    kind = models.CharField("النوع", max_length=11, choices=MessageKind, default=MessageKind.TEXT)
    text = models.TextField("النص", max_length=2000, blank=True)
    text_en = models.TextField(max_length=300, blank=True)  # system lines exist in both languages
    reply_to = models.ForeignKey("self", models.SET_NULL, null=True, blank=True, related_name="+")
    ref = models.CharField(max_length=40, blank=True)  # the venue, match or post it carries
    media = models.ForeignKey("uploads.Upload", models.SET_NULL, null=True, blank=True, related_name="+")
    # Made up by the phone. Sending again after a lost connection adds nothing.
    client_id = models.CharField(max_length=40, blank=True)
    created_at = models.DateTimeField("أُرسلت في", default=timezone.now)
    deleted_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        verbose_name = "رسالة"
        verbose_name_plural = "الرسائل"
        ordering = ["id"]
        indexes = [models.Index(fields=["thread", "-id"])]
        constraints = [
            models.UniqueConstraint(
                fields=["sender", "client_id"], condition=~Q(client_id=""), name="message_sent_once"
            ),
        ]

    def __str__(self):
        return self.text[:60] or self.get_kind_display()


class Reaction(models.Model):
    message = models.ForeignKey(Message, models.CASCADE, related_name="reactions")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")
    emoji = models.CharField(max_length=16)

    class Meta:
        constraints = [models.UniqueConstraint(fields=["message", "user", "emoji"], name="react_once")]
