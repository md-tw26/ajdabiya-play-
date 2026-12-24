"""Text helpers shared by search, tags and validation.

`normalize` folds Arabic spelling the same way the app does, so "احمد" finds
"أحمد" and "فاطمه" finds "فاطمة" whichever side does the searching.
"""

import re
from datetime import datetime

from django.utils import timezone

_MARKS = re.compile("[\u064b-\u065f\u0670\u0640]")  # tashkeel and tatweel
_SPACES = re.compile(r"\s+")
_HASHTAG = re.compile(r"#(\w+)")
_MENTION = re.compile(r"@([A-Za-z0-9_.]+)")

_FOLD = str.maketrans(
    {
        "أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا",
        "ى": "ي", "ئ": "ي", "ة": "ه", "ؤ": "و",
        **{chr(0x0660 + n): str(n) for n in range(10)},
        **{chr(0x06F0 + n): str(n) for n in range(10)},
    }
)  # fmt: skip


_DAYS_AR = ("الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد")
_MONTHS_AR = (
    "يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
    "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر",
)  # fmt: skip


def normalize(*parts: str | None) -> str:
    text = " ".join(p for p in parts if p)
    return _SPACES.sub(" ", _MARKS.sub("", text).translate(_FOLD).lower()).strip()


def western_digits(text: str) -> str:
    return text.translate(
        {**{0x0660 + n: str(n) for n in range(10)}, **{0x06F0 + n: str(n) for n in range(10)}}
    )


def hashtags(text: str) -> list[str]:
    """Each tag once, in the order it appears, as it was typed."""
    return list(dict.fromkeys(_HASHTAG.findall(text)))


def mentions(text: str) -> list[str]:
    return list(dict.fromkeys(m.rstrip(".").lower() for m in _MENTION.findall(text) if m.rstrip(".")))


def libyan_mobile(raw: str) -> str | None:
    """'091 234 5678', '+218 91…' or '91…' as '+2189XXXXXXXX'; None if it is not one."""
    digits = re.sub(r"[^0-9+]", "", western_digits(raw or ""))
    if digits.startswith("+218"):
        digits = digits[4:]
    elif digits.startswith("00218"):
        digits = digits[5:]
    elif digits.startswith("218") and len(digits) == 12:
        digits = digits[3:]
    digits = digits.removeprefix("0")
    return f"+218{digits}" if re.fullmatch(r"9\d{8}", digits) else None


def masked_phone(phone: str) -> str:
    return f"{phone[:6]} ••• {phone[-2:]}" if len(phone) >= 8 else phone


def spoken_clock(when: datetime) -> tuple[str, str]:
    """ "9:00 م" and "9:00 PM", in Libya's time: the way the app writes it."""
    at = timezone.localtime(when)
    hour, evening = at.hour % 12 or 12, at.hour >= 12
    return f"{hour}:{at:%M} {'م' if evening else 'ص'}", f"{hour}:{at:%M} {'PM' if evening else 'AM'}"


def spoken_time(when: datetime) -> tuple[str, str]:
    """ "يوم الجمعة 25 ديسمبر الساعة 9:00 م" and "on Friday 25 December at 9:00 PM"."""
    at = timezone.localtime(when)
    ar, en = spoken_clock(when)
    return (
        f"يوم {_DAYS_AR[at.weekday()]} {at.day} {_MONTHS_AR[at.month - 1]} الساعة {ar}",
        f"on {at:%A} {at.day} {at:%B} at {en}",
    )
