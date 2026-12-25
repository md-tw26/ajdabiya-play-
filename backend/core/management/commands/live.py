import os

from django.conf import settings
from django.core.files.storage import default_storage
from django.core.management import call_command
from django.core.management.base import BaseCommand, CommandError
from django.db import OperationalError, connection, connections

from accounts.models import Role, User
from config.database_url import hint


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

        try:
            connection.ensure_connection()
        except OperationalError as problem:
            where = connection.settings_dict["HOST"]
            raise CommandError(f"The database at {where} does not answer. {hint(where)}\n{problem}") from None
        call_command("migrate", interactive=False)
        with connection.cursor() as cursor:
            # See DB_OPTIONS in the settings: a pooler takes no start-up options.
            cursor.execute("ALTER ROLE CURRENT_USER SET jit = off")
        if hasattr(default_storage, "prepare"):
            default_storage.prepare()
        if settings.TRIAL and not User.objects.exists():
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
