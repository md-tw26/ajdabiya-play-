"""Money. A wallet's balance is changed in one place only (wallet/ledger.py),
always together with a line in the ledger that explains it, and the database
itself refuses a balance below zero."""

from django.db import models
from django.db.models import Q
from django.utils import timezone

from accounts.models import User
from core.models import Base


class Wallet(models.Model):
    user = models.OneToOneField(
        User, models.PROTECT, primary_key=True, related_name="wallet", verbose_name="المستخدم"
    )
    balance = models.IntegerField("الرصيد (د.ل)", default=0)
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "محفظة"
        verbose_name_plural = "المحافظ"
        constraints = [models.CheckConstraint(condition=Q(balance__gte=0), name="balance_never_negative")]

    def __str__(self):
        return f"{self.user}: {self.balance} د.ل"


class EntryKind(models.TextChoices):
    TOP_UP = "topUp", "شحن"
    PAYMENT = "payment", "دفع"
    REFUND = "refund", "استرداد"
    PRIZE = "prize", "جائزة"
    TRANSFER = "transfer", "تحويل"


class LedgerEntry(Base):
    """One line of a wallet's history. Never edited, never deleted: a mistake
    is put right with another line."""

    wallet = models.ForeignKey(Wallet, models.PROTECT, related_name="entries", verbose_name="المحفظة")
    kind = models.CharField("النوع", max_length=8, choices=EntryKind)
    amount = models.IntegerField("المبلغ (د.ل)")  # money in is positive, money out negative
    balance_after = models.IntegerField("الرصيد بعدها")
    title_ar = models.CharField("البيان", max_length=120)
    title_en = models.CharField(max_length=120)
    ref = models.CharField("المرجع", max_length=64, blank=True)
    # The same key can be written once, so a repeated request cannot pay twice.
    once_key = models.CharField(max_length=120, unique=True, editable=False)

    class Meta:
        verbose_name = "حركة محفظة"
        verbose_name_plural = "حركات المحافظ"
        ordering = ["-id"]
        constraints = [models.CheckConstraint(condition=~Q(amount=0), name="entry_moves_money")]

    def __str__(self):
        return f"{self.title_ar} {self.amount:+} د.ل"


class PaymentPurpose(models.TextChoices):
    TOP_UP = "topUp", "شحن المحفظة"
    BOOKING = "booking", "حجز ملعب"


class PaymentState(models.TextChoices):
    WAITING = "waiting", "بانتظار الدفع"
    PAID = "paid", "مدفوع"
    FAILED = "failed", "فشل"


class Payment(Base):
    """A card payment from start to finish. The app can only start one and ask
    how it is going; whether it was paid is asked of the payment company by the
    server."""

    user = models.ForeignKey(User, models.PROTECT, related_name="payments", verbose_name="المستخدم")
    purpose = models.CharField("الغرض", max_length=8, choices=PaymentPurpose)
    amount = models.PositiveIntegerField("المبلغ (د.ل)")
    state = models.CharField("الحالة", max_length=7, choices=PaymentState, default=PaymentState.WAITING)
    booking = models.ForeignKey(
        "bookings.Booking",
        models.PROTECT,
        null=True,
        blank=True,
        related_name="payments",
        verbose_name="الحجز",
    )
    provider = models.CharField("المزود", max_length=40)
    provider_ref = models.CharField("مرجع المزود", max_length=120, blank=True, db_index=True)
    next_step = models.JSONField(default=dict, blank=True)  # what the app should do now
    problem = models.CharField("سبب الفشل", max_length=40, blank=True)
    card_last4 = models.CharField("آخر 4 أرقام", max_length=4, blank=True)
    settled_at = models.DateTimeField("اكتمل في", null=True, blank=True)
    to_wallet = models.BooleanField("أُعيد إلى المحفظة", default=False)

    class Meta:
        verbose_name = "عملية دفع"
        verbose_name_plural = "عمليات الدفع"
        ordering = ["-id"]
        constraints = [
            models.CheckConstraint(condition=Q(amount__gt=0), name="payment_amount_positive"),
        ]

    def __str__(self):
        return f"{self.get_purpose_display()} {self.amount} د.ل ({self.get_state_display()})"


class SandboxCharge(models.Model):
    """What the pretend payment company remembers. Only the sandbox uses it."""

    ref = models.CharField(max_length=60, primary_key=True)
    amount = models.PositiveIntegerField()
    outcome = models.CharField(max_length=20, default="waiting")
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "عملية تجريبية"
        verbose_name_plural = "العمليات التجريبية"
