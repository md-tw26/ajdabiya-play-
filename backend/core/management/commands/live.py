import os
from time import perf_counter

from django.conf import settings
from django.core.files.storage import default_storage
from django.core.management import call_command
from django.core.management.base import BaseCommand, CommandError
from django.db import connection, connections

from accounts.models import Role, User
from config.database_url import hint, other_poolers

FAR = 0.03  # seconds there and back; a screen asks the database about ten times
WRONG = "password authentication failed"


class Command(BaseCommand):
    help = (
        "For a host that runs one container (Render, Railway, Fly): brings the "
        "database up to date, then runs the server. docker-compose.yml does "
        "these steps in containers of their own."
    )

    def add_arguments(self, parser):
        parser.add_argument("--port", type=int, default=int(os.environ.get("PORT", "8000")))
        parser.add_argument("--only-prepare", action="store_true", help="Do not start the server.")

    def handle(self, port, only_prepare, **options):
        if settings.DEBUG:
            raise CommandError("This command is for a real host: set DEBUG=0. While developing use `dev`.")
        if settings.TRIAL:
            self.stdout.write(self.style.WARNING("TRIAL is on: sample data, and anyone can enter."))
        else:
            call_command("check", deploy=True, fail_level="ERROR")

        self._reach_the_database()
        call_command("migrate", interactive=False)
        with connection.cursor() as cursor:
            # See DB_OPTIONS in the settings: a pooler takes no start-up options.
            cursor.execute("ALTER ROLE CURRENT_USER SET jit = off")
        first = not User.objects.exists()
        if hasattr(default_storage, "prepare"):
            self._prepare_the_storage(strict=first)
        if settings.TRIAL and first:
            self.stdout.write("Adding the sample data (once)…")
            call_command("seed_demo")
        self._admin()
        if only_prepare:
            return

        import uvicorn

        connections.close_all()  # The server's processes open their own.

        uvicorn.run(
            "config.asgi:application",
            host="0.0.0.0",  # noqa: S104  # nosec B104
            port=port,
            # Without Redis two processes cannot pass live messages to each other.
            workers=int(os.environ.get("WEB_CONCURRENCY", "1")) if settings.REDIS_URL else 1,
            proxy_headers=True,
            forwarded_allow_ips="*",
            ws_ping_interval=30,
        )

    def _reach_the_database(self):
        """One plain connection before the pool opens its own. The pool would keep
        trying a wrong password, for which Supabase shuts the door for a while,
        and would then only say that it waited in vain."""
        params = {**connection.get_connection_params(), "connect_timeout": 15}
        given = params.get("host", "")
        told = {}
        for host in [given, *other_poolers(given)]:
            try:
                trip = self._knock({**params, "host": host} if host else params)
            except connection.Database.OperationalError as problem:
                told[host] = str(problem)
                if "tenant" in told[given].lower() and WRONG not in told[host]:
                    continue  # The project is not here: look behind the next one.
                break
            if host != given:
                self.stdout.write(f"This Supabase project is behind {host}.")
                connection.settings_dict["HOST"] = host
                os.environ["DATABASE_URL"] = os.environ.get("DATABASE_URL", "").replace(given, host)
            if trip > FAR:
                self.stdout.write(
                    self.style.WARNING(
                        f"The database is far from this server: {trip * 1000:.0f} ms for every question. "
                        "Put both in the same region, or the app will be slow."
                    )
                )
            return
        where = next((host for host, said in told.items() if WRONG in said), given)
        raise CommandError(
            f"The database at {where} cannot be used. {hint(where, told[where])}\n{told[where]}"
        )

    @staticmethod
    def _knock(params) -> float:
        """Connects, and returns the seconds that one question takes."""
        trips = []
        with connection.Database.connect(**params) as line:
            for _ in range(3):
                start = perf_counter()
                line.execute("SELECT 1")
                trips.append(perf_counter() - start)
        return min(trips)

    def _prepare_the_storage(self, strict):
        """The first start has to get it right. Later on, a photo service that is
        out of order must not keep the whole server from starting."""
        try:
            default_storage.prepare()
        except OSError as problem:
            refused = any(code in str(problem) for code in (": 401 ", ": 403 "))
            advice = (
                "Supabase refuses the key. Copy one from Settings -> API Keys -> Secret keys into "
                "SUPABASE_SECRET_KEY."
                if refused
                else "Supabase Storage does not answer."
            )
            if strict:
                raise CommandError(f"{advice}\n{problem}") from None
            self.stderr.write(f"Photos cannot be saved now. {advice}\n{problem}")

    def _admin(self):
        """The first account of the admin site, from ADMIN_PASSWORD."""
        password = os.environ.get("ADMIN_PASSWORD", "")
        if not password:
            return
        team = User.objects.filter(is_superuser=True, is_active=True)
        if any(one.has_usable_password() for one in team):
            return  # Somebody can already get in. Passwords change over there.
        admin = team.filter(username="admin").first() or User(username="admin", name="مدير النظام")
        admin.role, admin.is_staff, admin.is_superuser, admin.profile_done = Role.ADMIN, True, True, True
        admin.set_password(password)
        admin.save()
        self.stdout.write('The admin site is ready: sign in as "admin" with ADMIN_PASSWORD.')
