"""A private PostgreSQL for a developer's computer.

`pip install -r requirements-dev.txt` brings a small PostgreSQL 16 with it. It
keeps its data in one folder, listens to this computer only and stops when the
server stops. The live server uses a normal PostgreSQL through DATABASE_URL.
"""

import atexit
import logging
import warnings
from pathlib import Path
from urllib.parse import parse_qs, urlparse

NAME = "ajdabiyaplay"


def embedded_database(folder: Path) -> dict:
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            import pixeltable_pgserver
    except ImportError as missing:
        raise RuntimeError(
            "No DATABASE_URL is set and the built-in PostgreSQL is not installed.\n"
            "Run: pip install -r requirements-dev.txt   (or set DATABASE_URL in .env)"
        ) from missing

    # Its own diary says nothing a developer needs, and says it after the
    # terminal is closed.
    logging.getLogger("pixeltable_pgserver").setLevel(logging.WARNING)
    folder.parent.mkdir(parents=True, exist_ok=True)
    server = pixeltable_pgserver.get_server(folder, cleanup_mode="stop")
    atexit.register(lambda: server)  # keep the handle until this process ends

    uri = urlparse(server.get_uri())
    host = uri.hostname or parse_qs(uri.query).get("host", [""])[0]
    _create_if_missing(host, uri.port)
    return {
        "ENGINE": "django.db.backends.postgresql",
        "NAME": NAME,
        "USER": uri.username or "postgres",
        "PASSWORD": uri.password or "",
        "HOST": host,
        "PORT": uri.port or "",
        "ATOMIC_REQUESTS": False,
    }


def _create_if_missing(host: str, port: int | None) -> None:
    import psycopg

    with psycopg.connect(host=host, port=port, user="postgres", dbname="postgres", autocommit=True) as db:
        found = db.execute("SELECT 1 FROM pg_database WHERE datname = %s", [NAME]).fetchone()
        if not found:
            db.execute(f"CREATE DATABASE \"{NAME}\" ENCODING 'UTF8' TEMPLATE template0")
