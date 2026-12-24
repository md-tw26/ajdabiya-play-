from datetime import timedelta

from django.db.models import Sum
from django.utils import timezone
from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from bookings.present import present_booking
from core.bundle import Bundle, bi
from core.errors import ApiError, not_found
from core.forms import read
from core.paging import page
from core.throttles import UserBurst, WriteRate
from wallet import payments
from wallet.models import LedgerEntry, Payment, PaymentPurpose, Wallet
from wallet.providers.sandbox import OUTCOMES, SandboxProvider


def _present_entry(e: LedgerEntry) -> dict:
    return {
        "id": str(e.id),
        "kind": e.kind,
        "amount": e.amount,
        "title": bi(e.title_ar, e.title_en),
        "at": e.created_at,
        "ref": e.ref,
    }


@api_view(["GET"])
def wallet(request):
    """My balance, what came in and went out in 30 days, and the latest lines."""
    mine, _ = Wallet.objects.get_or_create(user=request.user)
    month = mine.entries.filter(created_at__gt=timezone.now() - timedelta(days=30))
    rows, following = page(request, mine.entries.all(), size=30)
    return Response(
        {
            "balance": mine.balance,
            "in_30": month.filter(amount__gt=0).aggregate(n=Sum("amount"))["n"] or 0,
            "out_30": -(month.filter(amount__lt=0).aggregate(n=Sum("amount"))["n"] or 0),
            "entries": [_present_entry(e) for e in rows],
            "next": following,
        }
    )


class PaymentIn(serializers.Serializer):
    purpose = serializers.ChoiceField(PaymentPurpose)
    amount = serializers.IntegerField(min_value=1, required=False, default=0)
    booking_id = serializers.UUIDField(required=False, allow_null=True, default=None)


def _present(request, payment: Payment, status: int = 200):
    bundle = Bundle(request)
    return bundle.answer(
        status,
        payment={
            "id": str(payment.id),
            "purpose": payment.purpose,
            "amount": payment.amount,
            "state": payment.state,
            "problem": payment.problem,
            "next_step": payment.next_step,
            "to_wallet": payment.to_wallet,
        },
        booking=present_booking(payment.booking, bundle) if payment.booking else None,
    )


@extend_schema(request=PaymentIn)
@api_view(["POST"])
@throttle_classes([UserBurst, WriteRate])
def start(request):
    """Opens a card payment for a held booking or to fill the wallet.

    `next_step` says what the app should do: open the company's page, or show
    the test-card form in the sandbox."""
    form = read(request, PaymentIn)
    made = payments.start(request.user, form["purpose"], amount=form["amount"], booking_id=form["booking_id"])
    return _present(request, made, 201)


def _mine(request, payment_id) -> Payment:
    row = Payment.objects.filter(id=payment_id, user=request.user).first()
    if row is None:
        raise not_found("payment")
    return row


@api_view(["GET"])
def one(request, payment_id):
    """How a payment is going. The server asks the company before answering."""
    payments.refresh(_mine(request, payment_id).id)
    return _present(request, _mine(request, payment_id))


class TestCardIn(serializers.Serializer):
    card = serializers.ChoiceField(list(OUTCOMES))


@extend_schema(request=TestCardIn)
@api_view(["POST"])
def pay_with_test_card(request, payment_id):
    """Sandbox only: chooses what the pretend payment company will say."""
    row = _mine(request, payment_id)
    company = payments.provider()
    if not isinstance(company, SandboxProvider):
        raise ApiError("not_sandbox", "Test cards work in the sandbox only.", 404)
    company.pay(row.provider_ref, read(request, TestCardIn)["card"])
    payments.refresh(row.id)
    return _present(request, _mine(request, payment_id))


@extend_schema(request=None)
@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([])
def webhook(request):
    """The payment company tells us something changed.

    The message is only a hint: the server still asks the company itself."""
    ref = payments.provider().read_webhook(request)
    if not ref:
        raise ApiError("bad_signature", "This call was not signed by the company.", 403)
    row = Payment.objects.filter(provider_ref=ref).first()
    if row:
        payments.refresh(row.id)
    return Response(status=204)
