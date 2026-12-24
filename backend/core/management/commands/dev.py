import json
import socket
from http.client import HTTPConnection, HTTPException

from django.conf import settings
from django.core.management import call_command
from django.core.management.base import BaseCommand, CommandError

from accounts.models import User


def _address_on_the_network() -> str | None:
    """The address a phone on the same Wi-Fi can use."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        try:
            probe.connect(("192.168.1.1", 9))  # nothing is sent
            return probe.getsockname()[0]
        except OSError:
            return None


def _is_this_server(port: int) -> bool:
    """Whether the program that already holds the port is this same server."""
    line = HTTPConnection("127.0.0.1", port, timeout=5)
    try:
        line.request("GET", "/api/v1/health/")
        return json.loads(line.getresponse().read()).get("name") == "AjdabiyaPlay"
    except (OSError, HTTPException, ValueError, AttributeError):
        return False
    finally:
        line.close()


class Command(BaseCommand):
    help = "For developing: prepares the database, fills it once with sample data, and runs the server."

    def add_arguments(self, parser):
        parser.add_argument("--port", type=int, default=8000)
        parser.add_argument("--empty", action="store_true", help="Do not add the sample data.")
        parser.add_argument("--reload", action="store_true", help="Restart when a file changes.")

    def handle(self, port, empty, reload, **options):
        if not settings.DEBUG:
            raise CommandError("This command is for development. Set DEBUG=1 in .env.")
        with socket.socket() as probe:
            probe.settimeout(0.5)
            taken = probe.connect_ex(("127.0.0.1", port)) == 0
        if taken and _is_this_server(port):
            # Started by hand and then again by F5: nothing is wrong, go on.
            self._welcome(port, "AjdabiyaPlay server is ready (it was already running in another window)")
            return
        if taken:
            raise CommandError(
                f"Port {port} is already in use by another program. Close it, or add --port {port + 1}."
            )
        call_command("migrate", verbosity=0)
        if not empty and not User.objects.exists():
            self.stdout.write("Adding the sample data (once)…")
            call_command("seed_demo")
        self._welcome(port, "AjdabiyaPlay server is ready", "  Stop with Ctrl+C")
        import uvicorn

        uvicorn.run(
            "config.asgi:application",
            # A phone on the same Wi-Fi has to reach it.
            host="0.0.0.0",  # noqa: S104  # nosec B104
            port=port,
            reload=reload,
            log_level="warning",
            ws_ping_interval=30,
        )

    def _welcome(self, port, title, *more):
        lines = [
            "",
            self.style.SUCCESS(title),
            f"  On this computer        http://127.0.0.1:{port}",
            f"  In the Android emulator http://10.0.2.2:{port}",
        ]
        lan = _address_on_the_network()
        if lan and not lan.startswith("127."):
            lines.append(f"  On a phone (same Wi-Fi) http://{lan}:{port}")
        lines += [
            f"  Admin site              http://127.0.0.1:{port}/admin/",
            f"  API page                http://127.0.0.1:{port}/api/docs/",
            *more,
            "",
        ]
        self.stdout.write("\n".join(lines))
