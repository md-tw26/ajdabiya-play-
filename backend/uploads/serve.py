"""Hands out uploaded files while they live on the server's own disk.

A phone asks for a clip in pieces ("Range: bytes=0-1"). An iPhone plays nothing
from a server that cannot answer that, and Django's own helper cannot. With
S3-like storage the files never pass through here.
"""

import asyncio
import re
from pathlib import Path

from django.conf import settings
from django.core.exceptions import SuspiciousFileOperation
from django.http import Http404, HttpResponse, StreamingHttpResponse
from django.utils._os import safe_join
from django.views.decorators.http import require_safe

CHUNK = 256 * 1024
TYPES = {".jpg": "image/jpeg", ".png": "image/png", ".webp": "image/webp", ".mp4": "video/mp4"}
_RANGE = re.compile(r"bytes=(\d*)-(\d*)")


def _span(asked: str, size: int) -> tuple[int, int] | None:
    """First and last byte of "bytes=0-99", "bytes=100-" or "bytes=-500"
    (the last 500). None when the file has no such part."""
    found = _RANGE.fullmatch(asked.strip())
    if not found or found.groups() == ("", ""):
        return None
    first, last = found.groups()
    if not first:
        start, end = max(size - int(last), 0), size - 1
    else:
        start, end = int(first), min(int(last), size - 1) if last else size - 1
    return (start, end) if start <= end else None


async def _pieces(file: Path, start: int, length: int):
    handle = await asyncio.to_thread(file.open, "rb")
    try:
        await asyncio.to_thread(handle.seek, start)
        while length > 0:
            piece = await asyncio.to_thread(handle.read, min(CHUNK, length))
            if not piece:
                break
            length -= len(piece)
            yield piece
    finally:
        await asyncio.to_thread(handle.close)


@require_safe
async def media(request, path):
    try:
        file = Path(safe_join(settings.MEDIA_ROOT, path))
    except (SuspiciousFileOperation, ValueError) as outside:
        raise Http404 from outside
    kind = TYPES.get(file.suffix.lower())
    if kind is None or not await asyncio.to_thread(file.is_file):
        raise Http404
    size = (await asyncio.to_thread(file.stat)).st_size
    start, end, status = 0, size - 1, 200
    # Several parts at once ("bytes=0-9,20-29") are answered with the whole
    # file, which the standard allows.
    if (asked := request.headers.get("Range", "")) and "," not in asked:
        span = _span(asked, size)
        if span is None:
            return HttpResponse(status=416, headers={"Content-Range": f"bytes */{size}"})
        (start, end), status = span, 206
    length = end - start + 1
    headers = {
        "Accept-Ranges": "bytes",
        "Content-Length": str(length),
        # The name is random and a file never changes, so apps may keep it.
        "Cache-Control": "public, max-age=31536000, immutable",
    }
    if status == 206:
        headers["Content-Range"] = f"bytes {start}-{end}/{size}"
    if request.method == "HEAD":
        return HttpResponse(status=status, content_type=kind, headers=headers)
    return StreamingHttpResponse(
        _pieces(file, start, length), status=status, content_type=kind, headers=headers
    )
