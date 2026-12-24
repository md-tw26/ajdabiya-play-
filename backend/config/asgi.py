"""Entry point: normal requests go to Django, live connections to Channels."""

import asyncio
import os

from django.core.asgi import get_asgi_application

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings")
django_app = get_asgi_application()

from asgiref.sync import sync_to_async  # noqa: E402
from channels.routing import ProtocolTypeRouter, URLRouter  # noqa: E402
from django.conf import settings  # noqa: E402
from django.urls import path  # noqa: E402

from core import jobs  # noqa: E402
from realtime.consumer import LiveConsumer  # noqa: E402


async def _timed_jobs():
    while True:
        await sync_to_async(jobs.run_all)()
        await asyncio.sleep(jobs.EVERY)


async def lifespan(scope, receive, send):
    """Called once when the server starts and once when it stops."""
    task = None
    while True:
        message = await receive()
        if message["type"] == "lifespan.startup":
            if settings.JOBS_IN_SERVER:
                task = asyncio.create_task(_timed_jobs())
            await send({"type": "lifespan.startup.complete"})
        else:
            if task:
                task.cancel()
            await send({"type": "lifespan.shutdown.complete"})
            return


application = ProtocolTypeRouter(
    {
        "http": django_app,
        "websocket": URLRouter([path("ws/", LiveConsumer.as_asgi())]),
        "lifespan": lifespan,
    }
)
