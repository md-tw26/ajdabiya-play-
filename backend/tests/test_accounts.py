from datetime import timedelta

import pytest
from django.utils import timezone

from accounts import tokens
from accounts.models import AuthSession, CodeChallenge, Follow, User
from tests.conftest import PASSWORD, at, code

pytestmark = pytest.mark.django_db
V1 = "/api/v1"
NEW = {
    "name": "أحمد سالم",
    "phone": "0925551234",
    "password": "Kora2211x",
    "email": "a@x.ly",
    "role": "captain",
}


def sign_up(client, **change):
    started = client.post(f"{V1}/auth/sign-up/", {**NEW, **change})
    assert started.status_code == 201, started.json()
    return started.json()


def test_sign_up_needs_the_code_that_was_sent(client_of):
    c = client_of()
    challenge = sign_up(c)
    assert challenge["phone"] == "+21892 ••• 34"
    assert not User.objects.filter(phone="+218925551234").exists(), "no account before the code"
    body = {"challenge_id": challenge["challenge_id"], "code": "000000"}
    assert code(c.post(f"{V1}/auth/sign-up/verify/", body)) == "wrong_code"
    done = c.post(f"{V1}/auth/sign-up/verify/", {**body, "code": "123456", "device": "Pixel"})
    assert done.status_code == 201
    out = done.json()
    assert out["me"]["phone"] == "+218925551234" and out["me"]["profile_done"] is False
    assert out["included"]["users"][0]["role"] == "captain"

    c.credentials(HTTP_AUTHORIZATION=f"Bearer {out['keys']['access']}")
    assert c.get(f"{V1}/wallet/").json()["balance"] == 0
    assert [t["kind"] for t in c.get(f"{V1}/threads/").json()["threads"]] == ["system"]
    again = c.post(f"{V1}/auth/sign-up/verify/", {**body, "code": "123456"})
    assert code(again) == "code_expired", "a code works once"


def test_three_wrong_codes_close_the_attempt(client_of):
    c = client_of()
    body = {"challenge_id": sign_up(c)["challenge_id"]}
    codes = [code(c.post(f"{V1}/auth/sign-up/verify/", {**body, "code": str(n) * 6})) for n in (2, 3, 4)]
    assert codes == ["wrong_code", "wrong_code", "too_many_attempts"]
    assert code(c.post(f"{V1}/auth/sign-up/verify/", {**body, "code": "123456"})) == "too_many_attempts"


def test_codes_run_out_and_resending_waits(client_of):
    c = client_of()
    body = {"challenge_id": sign_up(c)["challenge_id"]}
    early = c.post(f"{V1}/auth/code/resend/", body)
    assert code(early) == "resend_too_soon" and 0 < early.json()["error"]["retry_after"] <= 31
    CodeChallenge.objects.update(sent_at=timezone.now() - timedelta(minutes=1))
    assert c.post(f"{V1}/auth/code/resend/", body).status_code == 200
    CodeChallenge.objects.update(expires_at=timezone.now() - timedelta(seconds=1))
    assert code(c.post(f"{V1}/auth/sign-up/verify/", {**body, "code": "123456"})) == "code_expired"


@pytest.mark.parametrize(
    ("change", "problem"),
    [
        ({"phone": "0212345678"}, "invalid_phone"),
        ({"password": "short1"}, "short_password"),
        ({"password": "onlyletters"}, "weak_password"),
        ({"password": "abcd1234"}, "password_too_common"),
        ({"role": "admin"}, "invalid"),
    ],
)
def test_sign_up_refuses_bad_forms(client_of, change, problem):
    assert code(client_of().post(f"{V1}/auth/sign-up/", {**NEW, **change})) == problem


def test_taken_phone_and_email(client_of, person):
    person(email="a@x.ly")
    assert code(client_of().post(f"{V1}/auth/sign-up/", NEW)) == "email_taken"
    User.objects.update(phone="+218925551234", email=None)
    assert code(client_of().post(f"{V1}/auth/sign-up/", {**NEW, "email": ""})) == "phone_taken"


def test_sign_in_with_phone_email_or_username(client_of, person):
    user = person(email="me@x.ly", username="Ali.Obeidi")
    for identifier in (user.phone, "0" + user.phone[4:], "ME@x.ly", "@ali.obeidi", "ALI.OBEIDI"):
        body = {"identifier": identifier, "password": PASSWORD}
        assert client_of().post(f"{V1}/auth/sign-in/", body).status_code == 200, identifier


def test_five_wrong_passwords_lock_and_the_wait_doubles(client_of, person):
    person(username="locked")
    c = client_of()
    bad, good = ({"identifier": "locked", "password": p} for p in ("nope", PASSWORD))
    left = [c.post(f"{V1}/auth/sign-in/", bad).json()["error"].get("attempts_left") for _ in range(4)]
    assert left == [4, 3, 2, 1]
    locked = c.post(f"{V1}/auth/sign-in/", bad)
    assert code(locked) == "account_locked" and locked.json()["error"]["retry_after"] == 30
    assert code(c.post(f"{V1}/auth/sign-in/", good)) == "account_locked", "even the right one waits"

    from accounts.models import SignInGuard

    SignInGuard.objects.update(locked_until=timezone.now() - timedelta(seconds=1))
    for _ in range(4):
        c.post(f"{V1}/auth/sign-in/", bad)
    assert c.post(f"{V1}/auth/sign-in/", bad).json()["error"]["retry_after"] == 60
    SignInGuard.objects.update(locked_until=None)
    assert c.post(f"{V1}/auth/sign-in/", good).status_code == 200


def test_unknown_accounts_look_like_wrong_passwords(client_of):
    answer = client_of().post(f"{V1}/auth/sign-in/", {"identifier": "nobody", "password": "x"})
    assert (answer.status_code, code(answer)) == (401, "invalid_credentials")


def test_refresh_keys_work_once_and_a_stolen_one_ends_the_session(client_of, person):
    keys = tokens.open_session(person())
    c = client_of()
    new = c.post(f"{V1}/auth/refresh/", {"refresh": keys["refresh"]}).json()["keys"]
    assert new["access"] != keys["access"]
    c.credentials(HTTP_AUTHORIZATION=f"Bearer {keys['access']}")
    assert code(c.get(f"{V1}/me/")) == "access_expired", "the old access key is dead"
    c.credentials()

    retry = c.post(f"{V1}/auth/refresh/", {"refresh": keys["refresh"]})
    assert retry.status_code == 200, "a lost answer can be asked for again at once"
    AuthSession.objects.update(refreshed_at=timezone.now() - timedelta(minutes=10))
    assert code(c.post(f"{V1}/auth/refresh/", {"refresh": keys["refresh"]})) == "session_ended"
    latest = retry.json()["keys"]["refresh"]
    assert code(c.post(f"{V1}/auth/refresh/", {"refresh": latest})) == "session_ended", "nobody keeps it"


def test_no_token_is_stored_readable(person):
    keys = tokens.open_session(person())
    row = AuthSession.objects.get()
    stored = " ".join(str(getattr(row, f.name)) for f in row._meta.fields)
    assert keys["access"] not in stored and keys["refresh"] not in stored


def test_sessions_can_be_listed_and_ended(client_of, person):
    user = person()
    other = tokens.open_session(user, device="Old phone")
    c = client_of(user)
    listed = c.get(f"{V1}/auth/sessions/").json()["sessions"]
    assert sorted(s["current"] for s in listed) == [False, True]
    assert c.delete(f"{V1}/auth/sessions/{other['session_id']}/").status_code == 204
    assert tokens.session_for(other["access"]) is None
    assert c.post(f"{V1}/auth/sign-out/").status_code == 204
    assert c.get(f"{V1}/me/").status_code == 401


def test_password_reset(client_of, person):
    user = person(username="forgot")
    device = tokens.open_session(user)
    c = client_of()
    known = c.post(f"{V1}/auth/password/reset/", {"identifier": "forgot"})
    unknown = c.post(f"{V1}/auth/password/reset/", {"identifier": "who_is_this"})
    assert known.status_code == unknown.status_code and known.json().keys() == unknown.json().keys()
    ghost = {"challenge_id": unknown.json()["challenge_id"], "code": "123456"}
    assert code(c.post(f"{V1}/auth/password/reset/check/", ghost)) == "wrong_code"

    body = {"challenge_id": known.json()["challenge_id"], "code": "123456"}
    assert c.post(f"{V1}/auth/password/reset/check/", body).status_code == 204
    assert (
        c.post(f"{V1}/auth/password/reset/finish/", {**body, "new_password": "NewPass99"}).status_code == 204
    )
    assert tokens.session_for(device["access"]) is None, "every device is signed out"
    user.refresh_from_db()
    assert user.check_password("NewPass99")


def test_changing_the_password_keeps_this_device(client_of, person):
    user = person()
    other = tokens.open_session(user)
    c = client_of(user)
    url = f"{V1}/auth/password/change/"
    assert code(c.post(url, {"current": "wrong", "new": "Another99"})) == "wrong_password"
    assert code(c.post(url, {"current": PASSWORD, "new": PASSWORD})) == "same_password"
    assert c.post(url, {"current": PASSWORD, "new": "Another99"}).status_code == 204
    assert c.get(f"{V1}/me/").status_code == 200 and tokens.session_for(other["access"]) is None


def test_profile_and_usernames(client_of, person):
    person(username="taken")
    user = person(username=None, looking_for_team=False)
    c = client_of(user)
    assert c.get(f"{V1}/auth/username/?username=TAKEN").json() == {"available": False}
    assert c.get(f"{V1}/auth/username/?username=admin").json() == {"available": False}
    assert code(c.patch(f"{V1}/me/", {"username": "Taken"})) == "username_taken"
    assert code(c.patch(f"{V1}/me/", {"username": "1bad"})) == "invalid"
    done = c.patch(
        f"{V1}/me/",
        {
            "username": "fresh",
            "city_id": "benghazi",
            "district_id": "east",
            "number": 7,
            "finish_profile": True,
        },
    ).json()
    card = done["included"]["users"][0]
    assert done["me"]["profile_done"] and card["username"] == "fresh" and card["city"]["en"] == "Benghazi"
    assert c.patch(f"{V1}/me/", {"role": "admin", "verified": True, "is_staff": True}).status_code == 200
    user.refresh_from_db()
    assert (user.role, user.verified, user.is_staff) == ("player", False, False), "these are not yours to set"


def test_private_accounts_approve_their_followers(client_of, person):
    star, fan = person("Star", private_account=True), person("Fan")
    post = client_of(star).post(f"{V1}/posts/", {"kind": "text", "text": "سر"}).json()["post"]
    f = client_of(fan)
    assert f.put(f"{V1}/people/{star.id}/follow/").json()["state"] == "pending"
    assert f.get(f"{V1}/people/{star.id}/posts/").json()["private"] is True
    assert f.get(f"{V1}/posts/{post['id']}/").status_code == 404
    notice = client_of(star).get(f"{V1}/notifications/").json()["notifications"][0]
    assert notice["ref_type"] == "followRequest" and notice["actionable"]
    assert client_of(star).post(f"{V1}/follow-requests/{notice['ref']}/", {"accept": True}).status_code == 204
    assert len(f.get(f"{V1}/people/{star.id}/posts/").json()["posts"]) == 1
    assert client_of(star).get(f"{V1}/notifications/").json()["notifications"][0]["accepted"] is True


def test_going_public_accepts_everyone_waiting(client_of, person):
    star, fan = person(private_account=True), person()
    client_of(fan).put(f"{V1}/people/{star.id}/follow/")
    client_of(star).patch(f"{V1}/me/", {"private_account": False})
    assert Follow.objects.get(follower=fan).state == "accepted"


def test_blocking_cuts_both_ways(client_of, person):
    a, b = person("A"), person("B")
    client_of(b).put(f"{V1}/people/{a.id}/follow/")
    client_of(b).post(f"{V1}/posts/", {"kind": "text", "text": "hello"})
    assert client_of(a).put(f"{V1}/people/{b.id}/block/").status_code == 204
    assert client_of(a).get(f"{V1}/posts/").json()["posts"] == []
    assert not Follow.objects.exists()
    assert code(client_of(b).put(f"{V1}/people/{a.id}/follow/")) == "blocked"
    thread = client_of(b).post(f"{V1}/threads/direct/", {"user_id": str(a.id)}).json()["thread"]["id"]
    assert code(client_of(b).post(f"{V1}/threads/{thread}/messages/", {"text": "hi"})) == "blocked"


def test_hidden_statistics_and_status(client_of, person):
    quiet, other = person(show_stats=False, show_online=False), person()
    from realtime import presence

    presence.arrived(quiet.id)
    seen = client_of(other).get(f"{V1}/people/{quiet.id}/").json()["included"]["users"][0]
    assert seen["stats"] is None and seen["online"] is False
    own = client_of(quiet).get(f"{V1}/people/{quiet.id}/").json()["included"]["users"][0]
    assert own["stats"] is not None and own["online"] is True


def test_private_details_never_leave_in_a_profile(client_of, person):
    user = person(email="secret@x.ly")
    text = client_of(person()).get(f"{V1}/people/{user.id}/").content.decode()
    assert "secret@x.ly" not in text and user.phone not in text


def test_closing_an_account(client_of, person, team_of, pitch):
    user, mate = person("Leaving", money=50), person("Stays")
    team = team_of(user, mate)
    c = client_of(user)
    c.post(f"{V1}/posts/", {"kind": "text", "text": "bye"})
    url = f"{V1}/me/close/"
    assert code(c.post(url, {"password": "wrong"})) == "wrong_password"
    assert code(c.post(url, {"password": PASSWORD})) == "wallet_not_empty"
    from wallet import ledger

    ledger.move(user, -50, "payment", "x", "x", once_key="empty")
    held = c.post(
        f"{V1}/bookings/hold/", {"venue_id": str(pitch().id), "start": at(2, 20).isoformat(), "minutes": 60}
    ).json()["booking"]["id"]
    c.post(f"{V1}/bookings/{held}/confirm/", {"method": "cash"})
    assert code(c.post(url, {"password": PASSWORD})) == "bookings_ahead"
    c.post(f"{V1}/bookings/{held}/cancel/")
    assert c.post(url, {"password": PASSWORD}).status_code == 204
    assert c.get(f"{V1}/me/").status_code == 401
    user.refresh_from_db()
    assert (user.phone, user.username, user.is_active, user.name_en) == (None, None, False, "Deleted account")
    assert not user.posts.exists()
    assert team.members.get().user == mate and team.members.get().role == "captain"
