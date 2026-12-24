"""A pretend payment company, so everything can be tried without real money.

It behaves like a real one from the outside: the app never tells the server
"I paid"; the server asks this class, and this class looks in its own table.
The app's test cards only choose what the pretend company will answer.
"""

import secrets

from django.conf import settings

from wallet.models import SandboxCharge
from wallet.providers.base import Checked, PaymentProvider, Started, Verdict

# What the app sends for each test card. The card number itself stays on the phone.
OUTCOMES = {
    "test_ok": "paid",
    "test_declined": "declined",
    "test_no_funds": "insufficient_funds",
}


class SandboxProvider(PaymentProvider):
    name = "sandbox"

    def start(self, payment):
        charge = SandboxCharge.objects.create(ref=f"sbx_{secrets.token_hex(12)}", amount=payment.amount)
        return Started(charge.ref, {"type": "sandbox_card"})

    def pay(self, ref: str, card: str) -> None:
        """The person typing a test card on the pretend company's page."""
        outcome = OUTCOMES.get(card, "declined")
        SandboxCharge.objects.filter(ref=ref, outcome="waiting").update(outcome=outcome)

    def check(self, ref):
        charge = SandboxCharge.objects.filter(ref=ref).first()
        if charge is None:
            return Checked(Verdict.FAILED, problem="unknown")
        if charge.outcome == "waiting":
            return Checked(Verdict.WAITING)
        if charge.outcome == "paid":
            return Checked(Verdict.PAID, amount=charge.amount, last4="4242")
        return Checked(Verdict.FAILED, problem=charge.outcome)

    def read_webhook(self, request):
        """A real company signs its calls. Here a shared word does the job."""
        word = settings.PAYMENT_SETTINGS.get("webhook_word", "")
        if not word or request.headers.get("X-Webhook-Word") != word:
            return None
        return str(request.data.get("ref", "")) or None

    def refund(self, ref, amount):
        return f"{ref}-refund"
