"""Keeps uploaded files in Supabase Storage, beside the database.

A host such as Render forgets its own disk at every restart, so files cannot
stay there. Set SUPABASE_SECRET_KEY and they go to a public "bucket" instead.
Phones then fetch them from Supabase directly.

The secret key belongs on this server only: never in the app or in git.
"""

import mimetypes
from urllib.parse import quote

import requests
from django.core.files.base import ContentFile
from django.core.files.storage import Storage
from django.utils.deconstruct import deconstructible

WAIT = (10, 120)  # seconds to connect, and to send or receive
KINDS = ["image/jpeg", "image/png", "image/webp", "video/mp4"]


@deconstructible
class SupabaseStorage(Storage):
    def __init__(self, url: str, key: str, bucket: str = "play"):
        self.root = f"{url}/storage/v1"
        self.key = key
        self.bucket = bucket

    def _ask(self, method: str, path: str, *, fine=(), **more) -> requests.Response:
        headers = {"apikey": self.key, **more.pop("headers", {})}
        answer = requests.request(method, f"{self.root}/{path}", headers=headers, timeout=WAIT, **more)
        if not answer.ok and answer.status_code not in fine:
            # The body says why. The key is only in the request, never in it.
            raise OSError(f"Supabase Storage: {method} {path}: {answer.status_code} {answer.text[:200]}")
        return answer

    def _at(self, name: str) -> str:
        return f"{self.bucket}/{quote(name)}"

    def prepare(self) -> None:
        """Makes the bucket, unless it is there."""
        there = self._ask("GET", f"bucket/{self.bucket}", fine=(400, 404))
        if not there.ok:
            form = {"id": self.bucket, "name": self.bucket, "public": True, "allowed_mime_types": KINDS}
            self._ask("POST", "bucket", json=form)

    # -------------------------------------------- what Django asks of it ----

    def _save(self, name: str, content) -> str:
        content.seek(0)
        kind = mimetypes.guess_type(name)[0] or "application/octet-stream"
        # A file never changes under its name, so phones may keep it for good.
        headers = {"Content-Type": kind, "Cache-Control": "max-age=31536000"}
        self._ask("POST", f"object/{self._at(name)}", data=content, headers=headers)
        return name

    def _open(self, name: str, mode: str = "rb") -> ContentFile:
        return ContentFile(self._ask("GET", f"object/{self._at(name)}").content, name=name)

    def delete(self, name: str) -> None:
        self._ask("DELETE", f"object/{self._at(name)}", fine=(400, 404))

    def exists(self, name: str) -> bool:
        return self._ask("HEAD", f"object/{self._at(name)}", fine=(400, 404)).ok

    def get_available_name(self, name: str, max_length: int | None = None) -> str:
        return name  # Names are made of fresh ids: nothing to look up first.

    def size(self, name: str) -> int:
        return int(self._ask("HEAD", f"object/{self._at(name)}").headers["Content-Length"])

    def url(self, name: str) -> str:
        return f"{self.root}/object/public/{self._at(name)}"
