from datetime import timedelta

import pytest
from django.utils import timezone

from bookings.models import Booking
from tests.conftest import at, code
from tests.test_booking import hold
from wallet import payments
from wallet.models import Payment, SandboxCharge, Wallet

pytestmark = pytest.mark.django_db
V1 = "/api/v1"


def pay(client, payment_id, card="test_ok"):
    return client.post(f"{V1}/payments/{payment_id}/test-card/", {"card": card})


def test_filling_the_wallet(client_of, person):
    c = client_of(person())
    opened = c.post(f"{V1}/payments/", {"purpose": "topUp", "amount": 150}).json()["payment"]
    assert opened["state"] == "waiting" and opened["next_step"] == {"type": "sandbox_card"}
    assert c.get(f"{V1}/payments/{opened['id']}/").json()["payment"]["state"] == "waiting"
    assert c.get(f"{V1}/wallet/").json()["balance"] == 0, "opening a payment moves nothing"
    assert pay(c, opened["id"]).json()["payment"]["state"] == "paid"
    for _ in range(3):
        c.get(f"{V1}/payments/{opened['id']}/")
    assert c.get(f"{V1}/wallet/").json()["balance"] == 150, "once, however often it is asked"


@pytest.mark.parametrize(
    ("card", "problem"), [("test_declined", "declined"), ("test_no_funds", "insufficient_funds")]
)
def test_refused_cards(client_of, person, card, problem):
    c = client_of(person())
    opened = c.post(f"{V1}/payments/", {"purpose": "topUp", "amount": 50}).json()["payment"]["id"]
    answer = pay(c, opened, card).json()["payment"]
    assert (answer["state"], answer["problem"]) == ("failed", problem)
    assert c.get(f"{V1}/wallet/").json()["balance"] == 0


@pytest.mark.parametrize("amount", [1, 5000])
def test_amount_limits(client_of, person, amount):
    assert (
        code(client_of(person()).post(f"{V1}/payments/", {"purpose": "topUp", "amount": amount}))
        == "bad_amount"
    )


def test_the_app_cannot_say_it_paid(client_of, person):
    """The only thing believed is the company's own answer, amount included."""
    c = client_of(person())
    opened = c.post(f"{V1}/payments/", {"purpose": "topUp", "amount": 1000}).json()["payment"]["id"]
    c.patch(f"{V1}/payments/{opened}/", {"state": "paid"})
    assert c.get(f"{V1}/payments/{opened}/").json()["payment"]["state"] == "waiting"
    SandboxCharge.objects.update(outcome="paid", amount=1)  # paid one dinar for a thousand
    assert c.get(f"{V1}/payments/{opened}/").json()["payment"]["problem"] == "wrong_amount"
    assert c.get(f"{V1}/wallet/").json()["balance"] == 0


def test_a_booking_paid_by_card(client_of, person, pitch):
    c = client_of(person())
    booking = hold(c, pitch(), at(1, 20)).json()["booking"]["id"]
    opened = c.post(f"{V1}/payments/", {"purpose": "booking", "booking_id": booking}).json()
    assert opened["payment"]["amount"] == 120, "the server sets the price"
    assert Booking.objects.get().hold_until > timezone.now() + timedelta(minutes=10), "more time to pay"
    done = pay(c, opened["payment"]["id"]).json()
    assert done["booking"]["state"] == "confirmed" and done["booking"]["method"] == "card"


def test_a_refused_card_leaves_time_to_try_again(client_of, person, pitch):
    c = client_of(person(money=200))
    booking = hold(c, pitch(), at(1, 20)).json()["booking"]["id"]
    opened = c.post(f"{V1}/payments/", {"purpose": "booking", "booking_id": booking}).json()["payment"]["id"]
    assert pay(c, opened, "test_declined").json()["booking"]["state"] == "held"
    assert c.post(f"{V1}/bookings/{booking}/confirm/", {"method": "wallet"}).status_code == 200


def test_paying_too_late_puts_the_money_in_the_wallet(client_of, person, pitch):
    venue, slow, quick = pitch(), person(), person(money=200)
    c = client_of(slow)
    booking = hold(c, venue, at(1, 20)).json()["booking"]["id"]
    opened = c.post(f"{V1}/payments/", {"purpose": "booking", "booking_id": booking}).json()["payment"]["id"]
    Booking.objects.update(hold_until=timezone.now() - timedelta(seconds=1))
    q = client_of(quick)
    second = hold(q, venue, at(1, 20)).json()["booking"]["id"]
    q.post(f"{V1}/bookings/{second}/confirm/", {"method": "wallet"})
    late = pay(c, opened).json()
    assert late["payment"]["state"] == "paid" and late["payment"]["to_wallet"] is True
    assert Wallet.objects.get(user=slow).balance == 120
    assert Booking.objects.filter(state="confirmed").count() == 1


def test_late_but_the_hour_is_still_free(client_of, person, pitch):
    c = client_of(person())
    booking = hold(c, pitch(), at(1, 20)).json()["booking"]["id"]
    opened = c.post(f"{V1}/payments/", {"purpose": "booking", "booking_id": booking}).json()["payment"]["id"]
    Booking.objects.update(state="expired")
    assert pay(c, opened).json()["booking"]["state"] == "confirmed"


def test_the_company_calls_us(client_of, person, settings):
    settings.PAYMENT_SETTINGS = {"webhook_word": "open-sesame"}
    user = person()
    opened = (
        client_of(user).post(f"{V1}/payments/", {"purpose": "topUp", "amount": 80}).json()["payment"]["id"]
    )
    row = Payment.objects.get(id=opened)
    SandboxCharge.objects.update(outcome="paid")
    stranger = client_of().post(f"{V1}/payments/webhook/", {"ref": row.provider_ref})
    assert stranger.status_code == 403 and Wallet.objects.filter(user=user, balance__gt=0).count() == 0
    known = client_of().post(
        f"{V1}/payments/webhook/", {"ref": row.provider_ref}, headers={"X-Webhook-Word": "open-sesame"}
    )
    assert known.status_code == 204 and Wallet.objects.get(user=user).balance == 80


def test_other_peoples_payments_are_invisible(client_of, person):
    opened = (
        client_of(person())
        .post(f"{V1}/payments/", {"purpose": "topUp", "amount": 80})
        .json()["payment"]["id"]
    )
    thief = client_of(person())
    assert thief.get(f"{V1}/payments/{opened}/").status_code == 404
    assert pay(thief, opened).status_code == 404


def test_forgotten_payments_are_closed(client_of, person):
    c = client_of(person())
    opened = c.post(f"{V1}/payments/", {"purpose": "topUp", "amount": 80}).json()["payment"]["id"]
    Payment.objects.update(created_at=timezone.now() - timedelta(hours=1))
    assert payments.refresh(opened).problem == "timed_out"
