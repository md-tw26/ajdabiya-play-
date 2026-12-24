from django.db import models

from accounts.models import User
from core.models import Base


class TicketState(models.TextChoices):
    OPEN = "open", "جديد"
    WORKING = "inProgress", "قيد المعالجة"
    RESOLVED = "resolved", "تم الحل"


class Ticket(Base):
    """A question to the team, or a report about a post, a person or a pitch."""

    number = models.PositiveIntegerField("الرقم", unique=True, editable=False)
    user = models.ForeignKey(User, models.CASCADE, related_name="tickets", verbose_name="المرسل")
    subject = models.CharField("الموضوع", max_length=120)
    category = models.CharField("التصنيف", max_length=30)
    message = models.TextField("الرسالة", max_length=2000)
    state = models.CharField("الحالة", max_length=10, choices=TicketState, default=TicketState.OPEN)
    report = models.BooleanField("بلاغ", default=False)
    target_type = models.CharField("نوع المبلَّغ عنه", max_length=12, blank=True)
    target_id = models.CharField(max_length=40, blank=True)
    target_label = models.CharField("المبلَّغ عنه", max_length=120, blank=True)
    reply = models.TextField("رد الفريق", max_length=2000, blank=True)
    updated_at = models.DateTimeField("آخر تحديث", auto_now=True)

    class Meta:
        verbose_name = "طلب أو بلاغ"
        verbose_name_plural = "الطلبات والبلاغات"
        ordering = ["-id"]

    def __str__(self):
        return f"T-{self.number} · {self.subject}"
