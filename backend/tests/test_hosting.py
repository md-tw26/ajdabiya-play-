"""The server on a host, with its database and files on Supabase."""

import json
import os
import re
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from io import BytesIO, StringIO
from unittest.mock import MagicMock

import pytest
from django.core.exceptions import ImproperlyConfigured
from django.core.files.base import ContentFile
from django.core.management import CommandError, call_command
from django.db import DatabaseError, connection, transaction
from django.test import RequestFactory
from PIL import Image

from accounts.models import User
from config.database_url import supabase_project, tidy
from core.management.commands import live
from core.middleware import AtTheDoor
from core.supabase import close_the_side_door
from uploads.service import save_image
from uploads.supabase import SupabaseStorage

V1 = "/api/v1"


# ------------------------------------------------------------ the front door ----


def test_the_host_may_ask_whether_the_server_lives(client, settings):
    settings.SECURE_SSL_REDIRECT = True
    settings.ALLOWED_HOSTS = ["play.example.ly"]
    answer = client.get("/healthz", headers={"host": "10.1.2.3:8000"})
    assert (answer.status_code, answer.content) == (200, b"ok")
    assert client.get(f"{V1}/health/", headers={"host": "10.1.2.3:8000"}).status_code == 400


def test_who_is_really_calling(settings):
    seen = []
    settings.CLIENT_IP_HEADER = "CF-Connecting-IP"
    door = AtTheDoor(lambda request: seen.append(request.META["REMOTE_ADDR"]))
    door(RequestFactory().get("/", HTTP_CF_CONNECTING_IP="41.252.1.2", REMOTE_ADDR="10.0.0.1"))
    door(RequestFactory().get("/", REMOTE_ADDR="10.0.0.1"))
    settings.CLIENT_IP_HEADER = ""
    door = AtTheDoor(lambda request: seen.append(request.META["REMOTE_ADDR"]))
    door(RequestFactory().get("/", HTTP_CF_CONNECTING_IP="1.1.1.1", REMOTE_ADDR="10.0.0.1"))  # not believed
    assert seen == ["41.252.1.2", "10.0.0.1", "10.0.0.1"]


# --------------------------------------------------------------- the settings ----


def _settings(**env) -> dict:
    """What the settings make of these variables, in a process of its own."""
    code = (
        "import json; from django.conf import settings as s; d = s.DATABASES['default'];"
        "print(json.dumps([d['OPTIONS'], d.get('DISABLE_SERVER_SIDE_CURSORS', False), s.ALLOWED_HOSTS,"
        "s.CSRF_TRUSTED_ORIGINS, s.OTP_FIXED_CODE, s.PAYMENT_PROVIDER,"
        "[d['HOST'], d['USER'], d['PASSWORD']]]))"
    )
    plain = {"PATH": os.environ["PATH"], "DJANGO_SETTINGS_MODULE": "config.settings", "SECRET_KEY": "x" * 60}
    done = subprocess.run(
        [sys.executable, "-c", code],
        env={**plain, "DEBUG": "0", **env},
        capture_output=True,
        text=True,
        check=True,
    )
    names = ("options", "no_cursors", "hosts", "origins", "code", "cards", "database")
    return dict(zip(names, json.loads(done.stdout), strict=True))


def test_a_supabase_pooler_gets_what_it_understands():
    host = "aws-0-eu-central-1.pooler.supabase.com"
    session = _settings(DATABASE_URL=f"postgresql://postgres.abc:p%40ss@{host}:5432/postgres?sslmode=require")
    assert "options" not in session["options"] and session["options"]["sslmode"] == "require"
    assert session["options"]["pool"]["max_size"] == 8 and not session["no_cursors"]
    assert _settings(DATABASE_URL=f"postgresql://postgres.abc:p@{host}:6543/postgres")["no_cursors"]
    own = _settings(DATABASE_URL="postgres://play:p@db:5432/play")
    assert own["options"]["options"] == "-c jit=off"


@pytest.mark.parametrize(
    ("typed", "password"),
    [
        ("Simple2026", "Simple2026"),
        ("a@b#c/d?e:f", "a@b#c/d?e:f"),  # as it is
        ("a%40b%23c", "a@b#c"),  # already written for an address
        ("50%off", "50%off"),
    ],
)
def test_any_password_can_be_pasted(typed, password):
    from environ import Env

    pasted = f' "postgresql://postgres.abcdefghij:{typed}@aws-0-x.pooler.supabase.com:5432/postgres" '
    read = Env.db_url_config(tidy(pasted))
    assert read["PASSWORD"] == password and read["USER"] == "postgres.abcdefghij"
    assert read["HOST"] == "aws-0-x.pooler.supabase.com" and read["NAME"] == "postgres"
    assert supabase_project(tidy(pasted)) == "https://abcdefghij.supabase.co"


@pytest.mark.parametrize(
    "place", ["[YOUR-PASSWORD]", "[YOUR-DATABASE-PASSWORD]", "[PASSWORD]", "%5BYOUR-PASSWORD%5D", "older"]
)
@pytest.mark.parametrize("typed", ["Simple2026", " $a@b#c/d?e:f% ", "a%40b", "[odd]"])
def test_the_line_can_be_pasted_as_supabase_shows_it(place, typed):
    line = f"postgresql://postgres.abcdefghij:{place}@aws-0-x.pooler.supabase.com:5432/postgres"
    host, user, password = _settings(DATABASE_URL=line, DATABASE_PASSWORD=typed)["database"]
    assert (host, user, password) == ("aws-0-x.pooler.supabase.com", "postgres.abcdefghij", typed.strip())


def test_the_usual_mistakes_are_explained():
    line = "postgresql://postgres.abc:{}@aws-0-x.pooler.supabase.com:5432/postgres"
    for place in (
        "[YOUR-PASSWORD]",
        "[your password]",
        "[PASSWORD]",
        "YOUR-PASSWORD",
        "[YOUR-DATABASE-PASSWORD]",
    ):
        with pytest.raises(ImproperlyConfigured, match="DATABASE_PASSWORD"):
            tidy(line.format(place))
    assert tidy(line.format("[Simple2026]")) == line.format("Simple2026")  # the brackets stayed
    assert tidy(line.format("password")) == line.format("password")  # somebody's real one
    for whole in ("postgres://a@db/c", "sqlite:///x", ""):
        assert tidy(whole) == whole
    direct = "postgresql://postgres:x@db.abcdefghij.supabase.co:5432/postgres"
    assert supabase_project(direct) == "https://abcdefghij.supabase.co"
    assert supabase_project("postgres://play:p@db:5432/play") == ""


@pytest.mark.parametrize(
    ("host", "problem", "advice"),
    [
        ("db.abcdefghij.supabase.co", "Network is unreachable", "Session pooler"),
        ("aws-1-x.pooler.supabase.com", "FATAL:  Tenant or user not found", "The password is not the reason"),
        ("aws-1-x.pooler.supabase.com", "FATAL:  password authentication failed", "Reset database password"),
        ("aws-1-x.pooler.supabase.com", "FATAL: Circuit breaker open", "two minutes"),
        ("aws-1-x.pooler.supabase.com", "timeout expired", "paused"),
        ("db", 'password authentication failed for user "play"', "The password is not right."),
        ("db", "Connection refused", "Check DATABASE_URL."),
    ],
)
def test_the_first_start_says_what_to_correct(settings, monkeypatch, host, problem, advice):
    asked = []

    def refuse(**params):
        asked.append(params)
        raise connection.Database.OperationalError(problem)

    settings.DEBUG, settings.TRIAL = False, True
    monkeypatch.setattr(connection.Database, "connect", refuse)
    monkeypatch.setitem(connection.settings_dict, "HOST", host)
    with pytest.raises(CommandError) as told:
        call_command("live", only_prepare=True, stdout=StringIO())
    assert advice in str(told.value) and problem in str(told.value)
    assert "pool" not in asked[0]
    assert len(asked) == (4 if "Tenant" in problem else 1)  # one try, or Supabase shuts the door


@pytest.mark.parametrize("password", ["right", "wrong"])
def test_the_right_pooler_is_found(settings, monkeypatch, password):
    """The line may say aws-1 while the project is behind aws-0."""
    end = "-eu-west-1.pooler.supabase.com"

    def answer(host, **_):
        if host != "aws-0" + end:
            raise connection.Database.OperationalError("FATAL:  Tenant or user not found")
        if password == "wrong":
            raise connection.Database.OperationalError("FATAL:  password authentication failed")
        return MagicMock()

    monkeypatch.setattr(connection.Database, "connect", answer)
    monkeypatch.setitem(connection.settings_dict, "HOST", "aws-1" + end)
    monkeypatch.setenv("DATABASE_URL", f"postgresql://postgres.abc:x@aws-1{end}:5432/postgres")
    out = StringIO()
    if password == "wrong":
        with pytest.raises(CommandError, match=f"aws-0{end}.*The password is not right"):
            live.Command(stdout=out)._reach_the_database()
    else:
        live.Command(stdout=out)._reach_the_database()
        assert connection.settings_dict["HOST"] == "aws-0" + end and "aws-0" in os.environ["DATABASE_URL"]


def test_the_web_version_may_talk_to_the_server(client, settings):
    settings.CORS_ALLOWED_ORIGINS = ["https://play.example.ly"]
    settings.WEB_APP_URL = "https://play.example.ly"
    assert client.get("/").url == "https://play.example.ly"
    asks = {"origin": "https://play.example.ly", "access-control-request-method": "POST"}
    assert (
        client.options(f"{V1}/auth/sign-in/", headers=asks)["access-control-allow-origin"] == asks["origin"]
    )
    asks["origin"] = "https://elsewhere.example"
    assert "access-control-allow-origin" not in client.options(f"{V1}/auth/sign-in/", headers=asks)


@pytest.mark.parametrize(("trip", "warned"), [(0.04, True), (0, False)])
def test_a_database_in_another_continent_is_noticed(monkeypatch, trip, warned):
    class Line:
        def __enter__(self):
            return self

        def __exit__(self, *_):
            pass

        def execute(self, _):
            time.sleep(trip)

    out = StringIO()
    monkeypatch.setattr(connection.Database, "connect", lambda **_: Line())
    live.Command(stdout=out)._reach_the_database()
    assert ("same region" in out.getvalue()) is warned


def test_a_wrong_setting_is_told_in_one_line():
    line = "postgresql://postgres.abc:[YOUR-PASSWORD]@aws-0-x.pooler.supabase.com:5432/postgres"
    env = {
        "PATH": os.environ["PATH"],
        "SECRET_KEY": "x" * 60,
        "DEBUG": "0",
        "TRIAL": "1",
        "DATABASE_URL": line,
    }
    done = subprocess.run(
        [sys.executable, "manage.py", "live"], env=env, capture_output=True, text=True, check=False
    )
    assert done.returncode == 1 and "Traceback" not in done.stderr
    assert done.stderr.startswith("The settings are not complete. DATABASE_URL still has [YOUR-PASSWORD]")


def test_render_gives_the_server_its_name():
    on_render = _settings(DATABASE_URL="postgres://a:b@db/c", RENDER_EXTERNAL_HOSTNAME="play.onrender.com")
    assert on_render["hosts"] == ["play.onrender.com"]
    assert on_render["origins"] == ["https://play.onrender.com"]
    assert on_render["code"] == "" and "none" in on_render["cards"]
    trial = _settings(DATABASE_URL="postgres://a:b@db/c", TRIAL="1")
    assert trial["code"] == "123456" and "sandbox" in trial["cards"]


# ------------------------------------------------------- the database's side door ----


@pytest.mark.django_db
def test_visitors_of_supabase_find_every_table_closed():
    with connection.cursor() as cursor:
        # The database tidies its tables whenever it likes, and would get in the
        # way of one long transaction like this test. (A real start has none.)
        cursor.execute(
            "SELECT string_agg(quote_ident(relname), ', ') FROM pg_class"
            " WHERE relnamespace = 'public'::regnamespace AND relkind = 'r'"
        )
        cursor.execute(f"LOCK TABLE {cursor.fetchone()[0]}")
        for role in ("anon", "authenticated", "service_role"):
            cursor.execute("SELECT 1 FROM pg_roles WHERE rolname = %s", [role])
            if not cursor.fetchone():
                cursor.execute(f"CREATE ROLE {role}")  # undone with the test
            cursor.execute(f"GRANT USAGE ON SCHEMA public TO {role}")
            cursor.execute(f"GRANT ALL ON ALL TABLES IN SCHEMA public TO {role}")
        close_the_side_door()
        assert close_the_side_door() == 0  # nothing left open
        for role in ("anon", "service_role"):
            for table in ("accounts_user", "wallet_wallet", "django_session"):
                with pytest.raises(DatabaseError, match="permission denied"), transaction.atomic():
                    cursor.execute(f"SET LOCAL ROLE {role}")
                    cursor.execute(f"SELECT * FROM {table}")
        cursor.execute(
            "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace"
            " WHERE n.nspname = 'public' AND c.relkind = 'r' AND NOT c.relrowsecurity"
        )
        assert cursor.fetchone() == (0,)
    assert User.objects.count() == 0  # the server itself still reads and writes
    assert User.objects.create_user("+218910001000", "Kora2211x", name="Ali").pk


# --------------------------------------------------------------------- files ----


@pytest.fixture
def storage_service():
    """A small stand-in for Supabase Storage."""
    kept, asked = {}, []

    class Service(BaseHTTPRequestHandler):
        def _answer(self, status, body=b"{}", kind="application/json"):
            self.send_response(status)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(body)

        def _any(self):
            size = int(self.headers.get("Content-Length") or 0)
            body = self.rfile.read(size)
            asked.append((self.command, self.path, dict(self.headers)))
            if self.headers.get("apikey") != "the-key":
                return self._answer(401, b'{"message": "Unauthorized"}')
            path = self.path.removeprefix("/storage/v1/")
            if self.command == "POST":
                name = f"bucket/{json.loads(body)['id']}" if path == "bucket" else path
                kept[name] = (body, self.headers.get("Content-Type"))
                return self._answer(200)
            if path not in kept:
                return self._answer(400, b'{"error": "not_found"}')
            if self.command == "DELETE":
                del kept[path]
                return self._answer(200)
            return self._answer(200, *kept[path])

        do_GET = do_POST = do_DELETE = do_HEAD = _any

        def log_message(self, *args):
            pass

    service = HTTPServer(("127.0.0.1", 0), Service)
    threading.Thread(target=service.serve_forever, daemon=True).start()
    storage = SupabaseStorage(f"http://127.0.0.1:{service.server_port}", "the-key")
    storage.kept, storage.asked = kept, asked
    yield storage
    service.shutdown()
    service.server_close()


def test_files_live_in_supabase_storage(storage_service):
    s = storage_service
    s.prepare()
    s.prepare()  # the second time it is there
    made = json.loads(s.kept["bucket/play"][0])
    assert made["public"] is True and "text/html" not in made["allowed_mime_types"]
    assert [path for how, path, _ in s.asked if how == "POST"] == ["/storage/v1/bucket"]

    name = s.save("images/ab12/ab12.jpg", ContentFile(b"picture"))
    assert name == "images/ab12/ab12.jpg"
    assert s.kept["object/play/images/ab12/ab12.jpg"] == (b"picture", "image/jpeg")
    assert s.url(name) == f"{s.root}/object/public/play/images/ab12/ab12.jpg"
    assert s.exists(name) and s.size(name) == 7 and s.open(name).read() == b"picture"
    s.delete(name)
    s.delete(name)  # already gone: fine
    assert not s.exists(name)


def test_a_wrong_key_is_reported_without_showing_it(storage_service):
    storage_service.key = "a-wrong-secret"
    with pytest.raises(OSError, match="401") as problem:
        storage_service.save("images/x.jpg", ContentFile(b"x"))
    assert "a-wrong-secret" not in str(problem.value)


@pytest.mark.django_db
def test_the_first_start_insists_on_the_right_key(storage_service, trial, monkeypatch, person):
    monkeypatch.setattr("core.management.commands.live.default_storage", storage_service)
    storage_service.key = "a-wrong-secret"
    with pytest.raises(CommandError, match="SUPABASE_SECRET_KEY") as told:
        call_command("live", only_prepare=True, stdout=StringIO())
    assert "a-wrong-secret" not in str(told.value) and not User.objects.exists()

    person()  # Later on the server starts all the same, and says what is wrong.
    err = StringIO()
    call_command("live", only_prepare=True, stdout=StringIO(), stderr=err)
    assert "SUPABASE_SECRET_KEY" in err.getvalue() and "a-wrong-secret" not in err.getvalue()


def test_a_photo_someone_sends_ends_up_there(storage_service, person, monkeypatch):
    from uploads.models import Upload

    for field in ("file", "thumb"):
        monkeypatch.setattr(Upload._meta.get_field(field), "storage", storage_service)
    out = BytesIO()
    Image.new("RGB", (900, 600), (20, 90, 40)).save(out, "PNG")
    upload = save_image(person(), ContentFile(out.getvalue(), name="pitch.png"))
    assert upload.file.url.startswith(f"{storage_service.root}/object/public/play/images/")
    body, kind = storage_service.kept[f"object/play/{upload.file.name}"]
    assert kind == "image/jpeg" and Image.open(BytesIO(body)).size == (900, 600)
    assert f"object/play/{upload.thumb.name}" in storage_service.kept


# ----------------------------------------------------------- the first start ----


@pytest.fixture
def trial(settings):
    settings.DEBUG = False
    settings.TRIAL = settings.TRYING = True
    settings.OTP_FIXED_CODE = "123456"


@pytest.mark.django_db
def test_a_trial_is_ready_after_one_command(trial, client_of, monkeypatch):
    monkeypatch.setenv("ADMIN_PASSWORD", "only-the-owner-knows")
    out = StringIO()
    call_command("live", only_prepare=True, stdout=out)
    call_command("live", only_prepare=True, stdout=out)  # a restart changes nothing
    admin = User.objects.get(username="admin")
    assert admin.is_superuser and admin.check_password("only-the-owner-knows")
    assert User.objects.filter(is_superuser=True).count() == 1

    setup = client_of().get(f"{V1}/setup/").json()
    assert setup["test_mode"] and len(setup["demo"]) >= 4 and setup["payments"]["sandbox"]
    assert all(one["role"] != "admin" for one in setup["demo"])


@pytest.mark.django_db
@pytest.mark.parametrize("way_in", ["admin", "ajdabiyaplay"])
def test_the_code_everyone_knows_does_not_open_the_teams_accounts(trial, client_of, way_in):
    call_command("live", only_prepare=True, stdout=StringIO())
    c = client_of()
    start = c.post(f"{V1}/auth/password/reset/", {"identifier": way_in})
    assert start.status_code in (200, 201)  # the same answer as for anybody
    form = {"challenge_id": start.json()["challenge_id"], "code": "123456"}
    assert c.post(f"{V1}/auth/password/reset/check/", form).status_code == 400
    finish = c.post(f"{V1}/auth/password/reset/finish/", {**form, "password": "Mine12345x"})
    assert finish.status_code == 400
    assert not User.objects.filter(is_superuser=True).first().check_password("Mine12345x")


@pytest.mark.django_db
def test_a_live_server_gets_no_sample_data(settings, monkeypatch):
    settings.DEBUG = settings.TRIAL = settings.TRYING = False
    with pytest.raises(CommandError, match="live server"):
        call_command("seed_demo")
    monkeypatch.setattr("core.management.commands.live.call_command", lambda name, *a, **k: None)
    monkeypatch.setenv("ADMIN_PASSWORD", "only-the-owner-knows")
    call_command("live", only_prepare=True, stdout=StringIO())
    assert [u.username for u in User.objects.all()] == ["admin"]


def test_going_live_as_a_trial_is_refused(settings):
    from core.checks import ready_for_real_people

    settings.TRIAL = True
    assert "play.E004" in {problem.id for problem in ready_for_real_people(None)}


def test_a_hash_is_light_enough_for_a_small_host():
    from accounts.hashers import Argon2

    encoded = Argon2().encode("Kora2211x", "somesaltsomesalt")
    assert re.search(r"m=19456,t=2,p=1", encoded) and Argon2().verify("Kora2211x", encoded)
