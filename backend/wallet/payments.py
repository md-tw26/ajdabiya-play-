"""Card payments, from the first tap to the money arriving.

app: "I want to pay"  → start()   opens it with the payment company
app: "what happened?" → refresh() asks the company and, if it was paid,
                                  delivers what was bought, exactly once
company: webhook      → the same refresh(), even if the app was closed
"""

import logging
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.utils import timezone
from django.utils.module_loading import import_string

from accounts.models import User
from bookings import service as bookings
from bookings.models import Booking, BookingState
from core.errors import ApiError, conflict, not_found
from realtime import live
from wallet import ledger
from wallet.models import EntryKind, Payment, PaymentPurpose, PaymentState
from wallet.providers.base import PaymentProvider, Verdict

log = logging.getLogger(__name__)

TOP_UP_LEAST, TOP_UP_MOST = 5, 2000
GIVE_UP_AFTER = timedelta(minutes=30)


def provider() -> PaymentProvider:
    return import_string(settings.PAYMENT_PROVIDER)()


@transaction.atomic
def start(user: User, purpose: str, *, amount: int = 0, booking_id=None) -> Payment:
    booking = None
    if purpose == PaymentPurpose.BOOKING:
        booking = Booking.objects.select_for_update().filter(id=booking_id, user=user).first()
        if booking is None:
            raise not_found("booking")
        if booking.state != BookingState.HELD or booking.hold_until <= timezone.now():
            raise conflict("hold_expired", "The five minutes ran out. Choose the time again.")
        going = booking.payments.filter(state=PaymentState.WAITING).first()
        if going:
            return going
        amount = booking.total
        booking.hold_until = timezone.now() + bookings.CARD_HOLD_FOR
        booking.save(update_fields=["hold_until"])
    elif not TOP_UP_LEAST <= amount <= TOP_UP_MOST:
        raise ApiError("bad_amount", f"Between {TOP_UP_LEAST} and {TOP_UP_MOST} dinars.")
    company = provider()
    payment = Payment(user=user, purpose=purpose, amount=amount, booking=booking, provider=company.name)
    opened = company.start(payment)
    payment.provider_ref, payment.next_step = opened.ref, opened.next_step
    payment.save()
    return payment


def refresh(payment_id) -> Payment:
    """Asks the company about a waiting payment and acts on the answer. The row
    is locked, so the app and the webhook asking together deliver once."""
    with transaction.atomic():
        payment = Payment.objects.select_for_update().select_related("user").get(pk=payment_id)
        if payment.state != PaymentState.WAITING:
            return payment
        answer = provider().check(payment.provider_ref)
        if answer.verdict == Verdict.WAITING:
            if payment.created_at < timezone.now() - GIVE_UP_AFTER:
                _fail(payment, "timed_out")
            return payment
        if answer.verdict == Verdict.PAID and answer.amount == payment.amount:
            _deliver(payment, answer)
        elif answer.verdict == Verdict.PAID:
            log.error("payment %s: company says %s, expected %s", payment.id, answer.amount, payment.amount)
            _fail(payment, "wrong_amount")
        else:
            _fail(payment, answer.problem or "declined")
        return payment


def _fail(payment: Payment, problem: str) -> None:
    payment.state, payment.problem = PaymentState.FAILED, problem
    payment.settled_at = timezone.now()
    payment.save()
    if payment.booking_id:  # back to the short hold, so the person can try another way
        Booking.objects.filter(pk=payment.booking_id, state=BookingState.HELD).update(
            hold_until=timezone.now() + bookings.HOLD_FOR
        )
    live.changed("payment", users=[payment.user_id], id=payment.id)


def _deliver(payment: Payment, answer) -> None:
    payment.state, payment.card_last4 = PaymentState.PAID, answer.last4
    payment.settled_at = timezone.now()
    if payment.purpose == PaymentPurpose.BOOKING:
        booking = (
            Booking.objects.select_for_update(of=("self",)).select_related("venue").get(pk=payment.booking_id)
        )
        if not bookings.settle_card(booking):
            # Someone else has the hour now. The money is theirs, so it goes
            # to their wallet instead of getting lost.
            payment.to_wallet = True
            ledger.move(
                payment.user,
                payment.amount,
                EntryKind.REFUND,
                "دفعة بطاقة لحجز لم يكتمل",
                "Card payment for a booking that did not go through",
                ref=str(payment.id),
                once_key=f"payment:{payment.id}:to-wallet",
            )
    else:
        last4 = f" •••• {answer.last4}" if answer.last4 else ""
        ledger.move(
            payment.user,
            payment.amount,
            EntryKind.TOP_UP,
            f"شحن بالبطاقة{last4}",
            f"Card top-up{last4}",
            ref=str(payment.id),
            once_key=f"payment:{payment.id}:top-up",
        )
    payment.save()
    live.changed("payment", users=[payment.user_id], id=payment.id)
