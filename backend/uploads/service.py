"""Taking a picture or a clip safely.

A file is judged by what is inside it, not by its name. Pictures are decoded
and drawn again as JPEG, which drops location data and anything hidden.
"""

import io

from django.conf import settings
from django.core.files.base import ContentFile
from PIL import Image, ImageOps, UnidentifiedImageError

from accounts.models import User
from core.errors import ApiError
from core.ids import uuid7
from uploads.models import Upload, UploadKind

BIGGEST_SIDE = 1600
THUMB_SIDE = 480
MOST_PIXELS = 50_000_000  # a small file can unpack into a huge picture
KINDS = ("JPEG", "PNG", "WEBP")  # nothing else is even looked at


def _jpeg(picture: Image.Image, side: int, quality: int) -> tuple[ContentFile, tuple[int, int]]:
    copy = picture.copy()
    copy.thumbnail((side, side), Image.Resampling.LANCZOS)
    out = io.BytesIO()
    copy.save(out, "JPEG", quality=quality, progressive=True)
    return ContentFile(out.getvalue()), copy.size


def save_image(owner: User, file) -> Upload:
    if file.size > settings.MAX_IMAGE_BYTES:
        raise ApiError("file_too_big", "The picture is too big.", 413)
    try:
        picture = Image.open(file, formats=KINDS)
        if picture.width * picture.height > MOST_PIXELS:
            raise ApiError("file_too_big", "The picture is too big.", 413)
        picture.draft("RGB", (BIGGEST_SIDE, BIGGEST_SIDE))  # reads big photos faster
        picture = ImageOps.exif_transpose(picture)
        if picture.mode in ("RGBA", "LA", "P"):
            picture = picture.convert("RGBA")
            paper = Image.new("RGB", picture.size, (255, 255, 255))
            paper.paste(picture, mask=picture.getchannel("A"))
            picture = paper
        picture = picture.convert("RGB")
    except (UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError) as bad:
        raise ApiError("file_type", "Send a JPEG, PNG or WebP picture.", 415) from bad
    full, size = _jpeg(picture, BIGGEST_SIDE, 85)
    small, _ = _jpeg(picture, THUMB_SIDE, 78)
    upload = Upload(id=uuid7(), owner=owner, kind=UploadKind.IMAGE, width=size[0], height=size[1])
    upload.size = full.size
    upload.file.save("full.jpg", full, save=False)
    upload.thumb.save("thumb.jpg", small, save=False)
    upload.save()
    return upload


def save_video(owner: User, file, seconds: int) -> Upload:
    if file.size > settings.MAX_VIDEO_BYTES:
        raise ApiError("file_too_big", "The clip is too big.", 413)
    head = file.read(12)
    file.seek(0)
    if head[4:8] != b"ftyp":  # MP4 and MOV files start this way
        raise ApiError("file_type", "Send an MP4 clip.", 415)
    upload = Upload(id=uuid7(), owner=owner, kind=UploadKind.VIDEO, seconds=min(max(seconds, 0), 600))
    upload.size = file.size
    upload.file.save("clip.mp4", file, save=False)
    upload.save()
    return upload


def mine(user: User, upload_id, kind: UploadKind | None = None) -> Upload | None:
    """An upload that belongs to `user`, so nobody can attach someone else's."""
    if not upload_id:
        return None
    rows = Upload.objects.filter(id=upload_id, owner=user)
    found = (rows.filter(kind=kind) if kind else rows).first()
    if found is None:
        raise ApiError("upload_missing", "Send the file again.")
    return found
