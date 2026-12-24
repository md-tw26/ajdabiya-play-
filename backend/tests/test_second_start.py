"""Starting the server twice: by hand, then again by F5."""

import json
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from io import StringIO

import pytest
from django.core.management import CommandError, call_command


@pytest.fixture
def busy_port():
    """A port held by a program that answers every address with one text."""
    open_ones = []

    def hold(answer: str) -> int:
        class Program(BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200)
                self.end_headers()
                self.wfile.write(answer.encode())

            def log_message(self, *args):
                pass

        program = HTTPServer(("127.0.0.1", 0), Program)
        threading.Thread(target=program.serve_forever, daemon=True).start()
        open_ones.append(program)
        return program.server_port

    yield hold
    for program in open_ones:
        program.shutdown()
        program.server_close()


@pytest.fixture(autouse=True)
def developing(settings):
    settings.DEBUG = True


def test_it_goes_on_when_the_server_is_already_running(busy_port):
    out = StringIO()
    call_command("dev", port=busy_port(json.dumps({"ok": True, "name": "AjdabiyaPlay"})), stdout=out)
    assert "AjdabiyaPlay server is ready" in out.getvalue()  # what VS Code waits for


@pytest.mark.parametrize("answer", ["hello", "[]", '{"name": "Another"}'])
def test_it_stops_when_another_program_has_the_port(busy_port, answer):
    with pytest.raises(CommandError, match="already in use by another program"):
        call_command("dev", port=busy_port(answer))
