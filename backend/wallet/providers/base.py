"""The plug for a payment company.

The rest of the server knows only this class. To connect a real company:

1. Copy `sandbox.py`, name it after the company, and fill in the four methods
   from the company's own documentation.
2. Set PAYMENT_PROVIDER to the path of your class and put its keys in
   PAYMENT_SETTINGS (JSON) in `.env`.
3. Give the company the address `https://<your server>/api/v1/payments/webhook/`.

Nothing else changes, in the server or in the app.
"""

from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from enum import StrEnum


class Verdict(StrEnum):
    WAITING = "waiting"
    PAID = "paid"
    FAILED = "failed"


@dataclass(frozen=True)
class Started:
    """What the company answered when a payment was opened."""

    ref: str
    # What the app should do now: {"type": "redirect", "url": "https://…"} opens
    # the company's own page; {"type": "sandbox_card"} is for trying things out.
    next_step: dict = field(default_factory=dict)


@dataclass(frozen=True)
class Checked:
    verdict: Verdict
    amount: int = 0  # what was really paid, in whole dinars
    problem: str = ""  # "declined", "insufficient_funds", …
    last4: str = ""


class PaymentProvider(ABC):
    name = "provider"

    @abstractmethod
    def start(self, payment) -> Started:
        """Opens a payment of `payment.amount` dinars with the company."""

    @abstractmethod
    def check(self, ref: str) -> Checked:
        """Asks the company, server to server, what became of a payment. This is
        the only answer that is ever believed."""

    @abstractmethod
    def read_webhook(self, request) -> str | None:
        """The company calls us when something changed. Checks that the call
        really comes from them and returns the payment's ref, or None."""

    @abstractmethod
    def refund(self, ref: str, amount: int) -> str:
        """Sends money back to the card. Returns the company's reference."""
