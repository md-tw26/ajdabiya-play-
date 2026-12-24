"""Finding an account from what a person types."""

from accounts.models import User
from core.text import libyan_mobile


def canonical(identifier: str) -> str:
    """One spelling for each way of writing the same account."""
    text = (identifier or "").strip()
    if "@" in text and not text.startswith("@"):
        return text.lower()
    return libyan_mobile(text) or text.removeprefix("@").lower()


def by_identifier(identifier: str) -> User | None:
    key = canonical(identifier)
    if not key:
        return None
    people = User.objects.filter(deleted_at__isnull=True)
    if key.startswith("+218"):
        return people.filter(phone=key).first()
    if "@" in key:
        return people.filter(email__iexact=key).first()
    return people.filter(username__iexact=key).first()
