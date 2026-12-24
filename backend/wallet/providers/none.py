"""No payment company yet: people pay from the wallet or in cash, and fill the
wallet with cash at the team's desk (admin site → Wallets). The app hides every
card button while this is in use."""

from core.errors import conflict
from wallet.providers.base import Checked, PaymentProvider, Started, Verdict


class NoCards(PaymentProvider):
    name = "none"

    def start(self, payment) -> Started:
        raise conflict("cards_off", "Card payments are not open yet.")

    def check(self, ref) -> Checked:
        return Checked(Verdict.FAILED, problem="cards_off")

    def read_webhook(self, request) -> None:
        return None

    def refund(self, ref, amount) -> str:
        raise conflict("cards_off", "Card payments are not open yet.")
