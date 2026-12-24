"""Ids that sort by time.

A version-7 UUID starts with the moment it was made. Rows therefore sit in the
index in the order they were created, "newer than" is a simple comparison, and
nobody can guess the next id the way they can with 1, 2, 3.
"""

import os
import time
import uuid
from datetime import datetime


def uuid7(at: datetime | None = None) -> uuid.UUID:
    ns = int(at.timestamp() * 1_000_000_000) if at else time.time_ns()
    ms, rest = divmod(ns, 1_000_000)
    fraction = rest * 4096 // 1_000_000  # 12 more bits of time, so order holds inside one millisecond
    noise = int.from_bytes(os.urandom(8)) & ((1 << 62) - 1)
    return uuid.UUID(int=(ms & ((1 << 48) - 1)) << 80 | 0x7 << 76 | fraction << 64 | 0b10 << 62 | noise)
