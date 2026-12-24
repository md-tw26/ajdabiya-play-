from django.db import models

from core.models import Base


class UploadKind(models.TextChoices):
    IMAGE = "image", "صورة"
    VIDEO = "video", "فيديو"


def _folder(instance, name):
    return f"{instance.kind}s/{instance.id.hex[:4]}/{instance.id.hex}{name[name.rfind('.') :]}"


def _thumb_folder(instance, name):
    return f"thumbs/{instance.id.hex[:4]}/{instance.id.hex}.jpg"


class Upload(Base):
    """A picture or clip someone sent. Pictures are drawn again on the server,
    so hidden data in the file (such as where it was taken) never leaves it."""

    owner = models.ForeignKey(
        "accounts.User", models.CASCADE, related_name="uploads", verbose_name="صاحب الملف"
    )
    kind = models.CharField("النوع", max_length=5, choices=UploadKind)
    file = models.FileField("الملف", upload_to=_folder)
    thumb = models.FileField("المصغّرة", upload_to=_thumb_folder, blank=True)
    width = models.PositiveIntegerField(default=0)
    height = models.PositiveIntegerField(default=0)
    seconds = models.PositiveIntegerField("المدة", default=0)
    size = models.PositiveIntegerField("الحجم", default=0)

    class Meta:
        verbose_name = "ملف"
        verbose_name_plural = "الملفات"
        ordering = ["-id"]

    def __str__(self):
        return self.file.name
