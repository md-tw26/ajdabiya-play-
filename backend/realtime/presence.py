"""Who is online: a counter per person in the cache that runs out by itself,
so a phone that vanished without saying goodbye does not stay "online"."""

from django.core.cache import cache

LIFE = 75  # seconds; the app says "still here" every 30


def _key(user_id) -> str:
    return f"online:{user_id}"


def arrived(user_id) -> bool:
    """One more connection. True when the person was offline before it."""
    if cache.add(_key(user_id), 1, LIFE):
        return True
    try:
        cache.incr(_key(user_id))
    except ValueError:
        cache.set(_key(user_id), 1, LIFE)
        return True
    cache.touch(_key(user_id), LIFE)
    return False


def still_here(user_id) -> None:
    if not cache.touch(_key(user_id), LIFE):
        cache.set(_key(user_id), 1, LIFE)


def left(user_id) -> bool:
    """One connection less. True when it was the last one."""
    try:
        if cache.decr(_key(user_id)) > 0:
            return False
    except ValueError:
        return True
    cache.delete(_key(user_id))
    return True


def online_among(user_ids) -> set[str]:
    ids = {str(i) for i in user_ids}
    found = cache.get_many([_key(i) for i in ids])
    return {i for i in ids if found.get(_key(i), 0) and found[_key(i)] > 0}
