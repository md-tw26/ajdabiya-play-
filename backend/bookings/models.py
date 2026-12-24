"""One table holds everything that can take an hour of a pitch: a hold while
someone pays, a booking, and time the owner closed. A rule inside PostgreSQL
refuses two of them that overlap on the same pitch (see migration 0002), so a
double booking is impossible even if two requests arrive at the same instant."""

from django.contrib.postgres.fields import DateTimeRangeField
from django.db import models
from django.db.models import Q

from accounts.models import User
from core.models import Base
from venues.models import Venue


class BookingState(models.TextChoices):
    HELD = "held", "محجوز مؤقتاً"
    CONFIRMED = "confirmed", "مؤكد"
    BLOCKED = "blocked", "أغلقه الملعب"
    CANCELLED = "cancelled", "ملغى"
    EXPIRED = "expired", "انتهت المهلة"
    NO_SHOW = "noShow", "لم يحضر"


# The states that keep the hour busy. The database rule uses the same list.
TAKES_THE_HOUR = (BookingState.HELD, BookingState.CONFIRMED, BookingState.BLOCKED, BookingState.NO_SHOW)


class PayMethod(models.TextChoices):
    WALLET = "wallet", "المحفظة"
    CARD = "card", "بطاقة مصرفية"
    CASH = "cash", "نقداً في الملعب"


class Booking(Base):
    venue = models.ForeignKey(Venue, models.PROTECT, related_name="bookings", verbose_name="الملعب")
    user = models.ForeignKey(
        User, models.PROTECT, null=True, blank=True, related_name="bookings", verbose_name="الحاجز"
    )
    period = DateTimeRangeField("الموعد")
    minutes = models.PositiveSmallIntegerField("المدة بالدقائق")
    state = models.CharField("الحالة", max_length=9, choices=BookingState, default=BookingState.HELD)
    hold_until = models.DateTimeField("ينتهي الحجز المؤقت", null=True, blank=True)
    total = models.PositiveIntegerField("المبلغ (د.ل)", default=0)
    method = models.CharField("طريقة الدفع", max_length=6, choices=PayMethod, blank=True)
    paid_at = models.DateTimeField("دُفع في", null=True, blank=True)
    code = models.CharField("رمز الحجز", max_length=10, unique=True)
    # For hours the pitch itself writes in: a phone booking, maintenance, …
    note = models.CharField("ملاحظة", max_length=140, blank=True)
    guest_name = models.CharField("اسم الزبون", max_length=60, blank=True)
    guest_phone = models.CharField("هاتف الزبون", max_length=20, blank=True)
    cancelled_at = models.DateTimeField("أُلغي في", null=True, blank=True)
    cancelled_by = models.ForeignKey(
        User, models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="ألغاه"
    )
    refunded = models.PositiveIntegerField("المبلغ المردود", default=0)

    class Meta:
        verbose_name = "حجز"
        verbose_name_plural = "الحجوزات"
        ordering = ["-period"]
        indexes = [
            models.Index(fields=["user", "state"]),
            models.Index(fields=["hold_until"], condition=Q(state="held"), name="booking_open_holds"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=Q(minutes__in=[60, 90, 120]) | Q(user__isnull=True), name="booking_60_90_120"
            ),
            models.CheckConstraint(
                condition=~Q(state__in=["held", "confirmed", "noShow"]) | Q(user__isnull=False),
                name="booking_has_a_person",
            ),
        ]

    def __str__(self):
        return f"{self.code} · {self.venue}"

    @property
    def start(self):
        return self.period.lower

    @property
    def end(self):
        return self.period.upper
