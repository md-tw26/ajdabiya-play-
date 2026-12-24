"""Cursor pages: "give me 20 older than this id". Unlike page numbers they do
not skip or repeat rows when new ones arrive while someone is scrolling."""

import uuid
from contextlib import suppress

DEFAULT, MOST = 20, 50


def page(request, rows, *, size: int = DEFAULT, newest_first: bool = True):
    """Returns (rows of this page, cursor of the next page or None)."""
    with suppress(ValueError):
        size = min(MOST, max(1, int(request.query_params.get("limit", size))))
    cursor = request.query_params.get("cursor")
    if cursor:
        with suppress(ValueError):
            cursor = uuid.UUID(cursor)
            rows = rows.filter(id__lt=cursor) if newest_first else rows.filter(id__gt=cursor)
    found = list(rows.order_by("-id" if newest_first else "id")[: size + 1])
    more = len(found) > size
    found = found[:size]
    return found, (str(found[-1].id) if more else None)
