import threading
from datetime import timedelta

import pytest
from django.db import IntegrityError, connection, connections, transaction
from django.utils import timezone

from bookings import service
from bookings.models import Booking, BookingState
from core.errors import ApiError
from notifications.models import Notification
from tests.conftest import at, code
from wallet.models import LedgerEntry, Wallet

pytestmark = pytest.mark.django_db
V1 = "/api/v1"


def hold(client, venue, start, minutes=60):
    body = {"venue_id": str(venue.id), "start": start.isoformat(), "minutes": minutes}
    return client.post(f"{V1}/bookings/hold/", body)


def confirm(client, answer, method="wallet"):
    booking_id = answer.json()["booking"]["id"]
    return client.post(f"{V1}/bookings/{booking_id}/confirm/", {"method": method})


def race(count, work):
    """Runs `work(i)` in `count` threads that start together, each with its own
    database connection, like separate requests on a live server."""
    gate, results = threading.Barrier(count), [None] * count

    def run(i):
        try:
            gate.wait()
            results[i] = work(i)
        except Exception as problem:
            results[i] = problem
        finally:
            connections.close_all()

    threads = [threading.Thread(target=run, args=(i,)) for i in range(count)]
    [t.start() for t in threads]
    [t.join() for t in threads]
    return results


# -------------------------------------------------------- double booking ----


def test_the_database_itself_refuses_an_overlap(pitch, person):
    venue, user = pitch(), person()

    def row(start, minutes, **more):
        period = (start, start + timedelta(minutes=minutes))
        fields = {"venue": venue, "user": user, "minutes": minutes, "state": "confirmed", **more}
        return Booking.objects.create(period=period, code=str(Booking.objects.count()), **fields)

    row(at(1, 20), 90)
    for start, minutes in ((at(1, 20), 60), (at(1, 21), 60), (at(1, 19), 120), (at(1, 19), 90)):
        with pytest.raises(IntegrityError, match="booking_no_overlap"), transaction.atomic():
            row(start, minutes)
    row(at(1, 19), 60)  # ends as the other starts
    row(at(1, 21) + timedelta(minutes=30), 60)
    row(at(1, 20), 60, state="cancelled")  # a cancelled booking takes nothing
    row(at(1, 20), 60, venue=pitch(name_ar="آخر"))


@pytest.mark.django_db(transaction=True)
def test_twenty_people_press_at_once_and_one_gets_the_hour(pitch, person):
    venue = pitch()
    people = [person(f"P{i}", money=200) for i in range(20)]

    def press(i):
        held = service.hold(people[i], venue, at(1, 21), 60)
        return service.confirm(people[i], held.id, "wallet")

    results = race(20, press)
    won = [r for r in results if isinstance(r, Booking)]
    lost = [r for r in results if isinstance(r, ApiError)]
    assert len(won) == 1 and len(lost) == 19, results
    assert {r.code for r in lost} == {"slot_taken"}
    assert Booking.objects.filter(state__in=["held", "confirmed"]).count() == 1
    assert sorted(Wallet.objects.values_list("balance", flat=True)) == [80] + [200] * 19, "one person paid"


@pytest.mark.django_db(transaction=True)
def test_pressing_confirm_many_times_pays_once(pitch, person):
    user = person(money=500)
    held = service.hold(user, pitch(), at(1, 18), 60)
    results = race(8, lambda i: service.confirm(user, held.id, "wallet"))
    assert all(isinstance(r, Booking) for r in results), results
    assert user.wallet.__class__.objects.get(user=user).balance == 380
    assert LedgerEntry.objects.filter(kind="payment").count() == 1


@pytest.mark.django_db(transaction=True)
def test_a_wallet_never_goes_below_zero_even_in_a_race(pitch, person):
    user = person(money=300)
    from wallet import ledger

    results = race(10, lambda i: ledger.move(user, -100, "payment", "x", "x", once_key=f"race:{i}"))
    paid = [r for r in results if isinstance(r, LedgerEntry)]
    assert len(paid) == 3
    assert {r.code for r in results if isinstance(r, ApiError)} == {"insufficient_funds"}
    assert Wallet.objects.get(user=user).balance == 0
    with connection.cursor() as cursor, pytest.raises(IntegrityError):
        cursor.execute("UPDATE wallet_wallet SET balance = -1 WHERE user_id = %s", [user.id])


# --------------------------------------------------------------- the rest ----


def test_hold_pay_and_see_it(client_of, person, pitch):
    venue, user, other = pitch(), person(money=200), person()
    c = client_of(user)
    held = hold(c, venue, at(1, 20), 90)
    assert held.status_code == 201
    assert held.json()["booking"]["total"] == 180
    day = at(1, 0).date().isoformat()
    busy = client_of(other).get(f"{V1}/availability/?venue={venue.id}&day={day}").json()["busy"]
    assert [b["state"] for b in busy[str(venue.id)]] == ["held"]
    assert c.get(f"{V1}/availability/?venue={venue.id}&day={day}").json()["busy"] == {}, "not in my own way"

    done = confirm(c, held)
    assert done.json()["booking"]["state"] == "confirmed" and done.json()["booking"]["paid"]
    assert c.get(f"{V1}/wallet/").json()["balance"] == 20
    states = [
        client_of(u)
        .get(f"{V1}/availability/?venue={venue.id}&day={day}")
        .json()["busy"][str(venue.id)][0]["state"]
        for u in (user, other, None)
    ]
    assert states == ["mine", "booked", "booked"]
    assert Notification.objects.filter(user=venue.owner, ref_type="venueBooking").count() == 1


def test_not_enough_money_keeps_the_hold(client_of, person, pitch):
    c = client_of(person(money=50))
    held = hold(c, pitch(), at(1, 20))
    answer = confirm(c, held)
    assert code(answer) == "insufficient_funds" and answer.json()["error"]["balance"] == 50
    assert Booking.objects.get().state == "held"


def test_a_hold_runs_out(client_of, person, pitch):
    venue, late, quick = pitch(), person(money=200), person(money=200)
    held = hold(client_of(late), venue, at(1, 20))
    assert code(hold(client_of(quick), venue, at(1, 20))) == "slot_taken"
    Booking.objects.update(hold_until=timezone.now() - timedelta(seconds=1))
    assert hold(client_of(quick), venue, at(1, 20)).status_code == 201
    assert code(confirm(client_of(late), held)) == "hold_expired"


def test_choosing_another_time_lets_the_first_go(client_of, person, pitch):
    venue, c = pitch(), client_of(person())
    hold(c, venue, at(1, 20))
    hold(c, venue, at(1, 22))
    assert Booking.objects.filter(state="held").count() == 1
    assert c.delete(f"{V1}/bookings/hold/").status_code == 204
    assert not Booking.objects.filter(state="held").exists()


@pytest.mark.parametrize(
    ("start", "minutes", "problem"),
    [
        (at(1, 7), 60, "bad_time"),  # before it opens
        (at(2, 1), 90, "bad_time"),  # would end after 2 a.m.
        (at(1, 20) + timedelta(minutes=30), 60, "bad_time"),  # not on the hour
        (at(-1, 20), 60, "in_past"),
        (at(20, 20), 60, "too_far"),
    ],
)
def test_impossible_times(client_of, person, pitch, start, minutes, problem):
    assert code(hold(client_of(person()), pitch(), start, minutes)) == problem


def test_after_midnight_belongs_to_the_evening_before(client_of, person, pitch):
    assert hold(client_of(person()), pitch(), at(2, 1), 60).status_code == 201


def test_a_paused_pitch_takes_nobody(client_of, person, pitch):
    assert code(hold(client_of(person()), pitch(state="paused"), at(1, 20))) == "venue_closed"


def test_refunds_by_time_left(client_of, person, pitch):
    user = person(money=1000)
    c, venue = client_of(user), pitch(open_hour=0, close_hour=30)
    booking_id = confirm(c, hold(c, venue, at(3, 20))).json()["booking"]["id"]
    done = c.post(f"{V1}/bookings/{booking_id}/cancel/").json()["booking"]
    assert (done["state"], done["refunded"]) == ("cancelled", 120)
    assert c.get(f"{V1}/wallet/").json()["balance"] == 1000
    assert code(c.post(f"{V1}/bookings/{booking_id}/cancel/")) == "not_cancellable"

    second = confirm(c, hold(c, venue, at(3, 20))).json()["booking"]["id"]
    soon = timezone.now() + timedelta(hours=2)
    Booking.objects.filter(pk=second).update(period=(soon, soon + timedelta(hours=1)))
    assert c.post(f"{V1}/bookings/{second}/cancel/").json()["booking"]["refunded"] == 60, "half"


def test_cash_is_for_two_bookings_at_most(client_of, person, pitch):
    c, venue = client_of(person()), pitch()
    for hour in (18, 19):
        assert confirm(c, hold(c, venue, at(1, hour)), "cash").status_code == 200
    assert code(confirm(c, hold(c, venue, at(1, 20)), "cash")) == "too_many_cash"


def test_nobody_touches_another_persons_booking(client_of, person, pitch):
    owner, thief = client_of(person(money=200)), client_of(person(money=200))
    held = hold(owner, pitch(), at(1, 20))
    booking_id = held.json()["booking"]["id"]
    assert confirm(thief, held).status_code == 404
    confirm(owner, held)
    for request in (
        thief.get(f"{V1}/bookings/{booking_id}/"),
        thief.post(f"{V1}/bookings/{booking_id}/cancel/"),
        thief.post(f"{V1}/manage/bookings/{booking_id}/cancel/"),
        thief.post(f"{V1}/manage/bookings/{booking_id}/paid/"),
    ):
        assert request.status_code == 404


# ---------------------------------------------------- the pitch's own day ----


def test_running_a_pitch(client_of, person, pitch):
    boss, helper, player = (
        person(role="venueOwner"),
        person("Helper", username="helper"),
        person("Ali", money=300),
    )
    venue = pitch(owner=boss)
    b, h, p = client_of(boss), client_of(helper), client_of(player)
    day = f"{V1}/manage/venues/{venue.id}/days/{at(1, 0).date().isoformat()}/"
    assert h.get(day).status_code == 404, "not staff yet"
    assert b.post(f"{V1}/manage/venues/{venue.id}/staff/", {"username": "@Helper"}).status_code == 201
    helper.refresh_from_db()
    assert helper.role == "venueEmployee"

    cash = confirm(p, hold(p, venue, at(1, 20)), "cash").json()["booking"]["id"]
    rows = h.get(day).json()["bookings"]
    assert rows[0]["guest_name"] == "Ali" and rows[0]["guest_phone"] == player.phone and not rows[0]["paid"]
    assert h.post(f"{V1}/manage/bookings/{cash}/paid/").json()["booking"]["paid"] is True

    closed = h.post(
        f"{V1}/manage/venues/{venue.id}/close/",
        {"start": at(1, 21).isoformat(), "minutes": 180, "note": "صيانة"},
    )
    assert closed.status_code == 201
    assert code(hold(p, venue, at(1, 22))) == "slot_taken"
    overlap = {"start": at(1, 20).isoformat(), "minutes": 60}
    assert code(h.post(f"{V1}/manage/venues/{venue.id}/close/", overlap)) == "slot_taken"
    assert h.post(f"{V1}/manage/bookings/{closed.json()['booking']['id']}/open/").status_code == 200
    paid = confirm(p, hold(p, venue, at(1, 22))).json()["booking"]["id"]

    assert b.post(f"{V1}/manage/bookings/{paid}/cancel/").json()["booking"]["refunded"] == 120, "all of it"
    assert p.get(f"{V1}/wallet/").json()["balance"] == 300
    assert code(h.patch(f"{V1}/manage/venues/{venue.id}/", {"price_per_hour": 1})) == "forbidden"
    assert b.patch(f"{V1}/manage/venues/{venue.id}/", {"price_per_hour": 150}).status_code == 200
    figures = b.get(f"{V1}/manage/venues/{venue.id}/summary/").json()
    assert figures["ahead"]["n"] == 1

    b.delete(f"{V1}/manage/venues/{venue.id}/staff/{helper.id}/")
    helper.refresh_from_db()
    assert helper.role == "player" and h.get(day).status_code == 404


def test_a_new_pitch_waits_for_approval(client_of, person):
    form = {
        "name_ar": "ملعب جديد", "city_id": "ajdabiya", "district_id": "east", "kind": "five",
        "surface": "artificial", "price_per_hour": 90, "open_hour": 16, "close_hour": 24,
    }  # fmt: skip
    assert code(client_of(person()).post(f"{V1}/manage/venues/", form)) == "forbidden"
    boss = client_of(person(role="venueOwner"))
    made = boss.post(f"{V1}/manage/venues/", form)
    assert made.json()["venues"][0]["state"] == "pending"
    assert client_of(person()).get(f"{V1}/venues/").json()["venues"] == []
    assert len(boss.get(f"{V1}/venues/").json()["venues"]) == 1
    assert code(boss.post(f"{V1}/manage/venues/", {**form, "close_hour": 10})) == "bad_hours"


def test_reviews_are_for_people_who_played(client_of, person, pitch):
    venue, user = pitch(), person()
    c, url = client_of(user), f"{V1}/venues/{venue.id}/reviews/"
    assert code(c.post(url, {"stars": 5})) == "cannot_review"
    Booking.objects.create(
        venue=venue,
        user=user,
        minutes=60,
        state=BookingState.CONFIRMED,
        code="X",
        period=(at(-2, 20), at(-2, 21)),
    )
    assert c.get(url).json()["can_review"] is True
    assert c.post(url, {"stars": 4, "text": "ممتاز"}).json()["venue"]["rating"] == 4.0
    assert code(c.post(url, {"stars": 1})) == "cannot_review", "once"
