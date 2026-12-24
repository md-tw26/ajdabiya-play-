"""Opening without a payment company: no cards, and cash at the team's desk."""

import uuid

import pytest

from notifications.models import Notification
from tests.conftest import PASSWORD, code
from wallet.models import LedgerEntry, Wallet

pytestmark = pytest.mark.django_db
V1 = "/api/v1"


def test_without_a_company_the_app_is_told_and_cards_stay_shut(client_of, person, settings):
    assert client_of().get(f"{V1}/setup/").json()["payments"]["cards"] is True
    settings.PAYMENT_PROVIDER = "wallet.providers.none.NoCards"
    told = client_of().get(f"{V1}/setup/").json()["payments"]
    assert told["cards"] is False and told["sandbox"] is False
    tried = client_of(person()).post(f"{V1}/payments/", {"purpose": "topUp", "amount": 50}, format="json")
    assert tried.status_code == 409 and code(tried) == "cards_off"
    assert not LedgerEntry.objects.exists()


@pytest.fixture
def desk(client, person):
    """The admin site, signed in as someone of the team."""
    boss = person("المدير", is_staff=True, is_superuser=True)
    assert client.login(username=boss.username, password=PASSWORD)
    return client


def send(desk, user, way, amount, once=None):
    form = {"way": way, "amount": amount, "note": "", "once": once or uuid.uuid4()}
    return desk.post(f"/admin/wallet/wallet/{user.pk}/cash/", form)


def test_cash_in_and_out(desk, person):
    player = person(money=20)
    once = uuid.uuid4()
    assert desk.get(f"/admin/wallet/wallet/{player.pk}/cash/").status_code == 200
    assert send(desk, player, "in", 100, once).status_code == 302
    assert send(desk, player, "in", 100, once).status_code == 302, "the same form again"
    assert Wallet.objects.get(user=player).balance == 120, "counted once"
    assert send(desk, player, "out", 50).status_code == 302
    assert Wallet.objects.get(user=player).balance == 70

    too_much = send(desk, player, "out", 500)
    assert too_much.status_code == 200 and "لا يكفي" in too_much.content.decode()
    assert Wallet.objects.get(user=player).balance == 70
    assert Notification.objects.filter(user=player, ref_type="wallet").count() >= 2


def test_the_desk_is_for_the_team_only(client, person):
    player = person(money=20)
    address = f"/admin/wallet/wallet/{player.pk}/cash/"
    assert client.get(address).status_code == 302, "sign in first"
    assert client.login(username=player.username, password=PASSWORD)
    assert client.post(address, {"way": "in", "amount": 999, "once": uuid.uuid4()}).status_code == 302
    helper = person("موظف", is_staff=True)  # may enter the site, but not touch money
    assert client.login(username=helper.username, password=PASSWORD)
    assert client.post(address, {"way": "in", "amount": 999, "once": uuid.uuid4()}).status_code == 403
    assert Wallet.objects.get(user=player).balance == 20
