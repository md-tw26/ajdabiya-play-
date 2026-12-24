from django.db import models
from django.utils import timezone

from core.ids import uuid7


class Base(models.Model):
    """What every table has: an id that sorts by time and a creation date."""

    id = models.UUIDField(primary_key=True, default=uuid7, editable=False)
    created_at = models.DateTimeField("تاريخ الإنشاء", default=timezone.now, editable=False)

    class Meta:
        abstract = True


class City(models.Model):
    """A city the app works in. Add one here and it appears in the app."""

    slug = models.SlugField("الرمز", primary_key=True)
    name_ar = models.CharField("الاسم بالعربية", max_length=60)
    name_en = models.CharField("الاسم بالإنجليزية", max_length=60)
    latitude = models.FloatField("خط العرض", null=True, blank=True)
    longitude = models.FloatField("خط الطول", null=True, blank=True)
    position = models.PositiveSmallIntegerField("الترتيب", default=100)
    active = models.BooleanField("ظاهرة في التطبيق", default=True)

    class Meta:
        verbose_name = "مدينة"
        verbose_name_plural = "المدن"
        ordering = ["position", "name_ar"]

    def __str__(self):
        return self.name_ar


class District(models.Model):
    city = models.ForeignKey(City, models.CASCADE, related_name="districts", verbose_name="المدينة")
    slug = models.SlugField("الرمز")
    name_ar = models.CharField("الاسم بالعربية", max_length=60)
    name_en = models.CharField("الاسم بالإنجليزية", max_length=60)
    position = models.PositiveSmallIntegerField("الترتيب", default=100)

    class Meta:
        verbose_name = "حي"
        verbose_name_plural = "الأحياء"
        ordering = ["position", "id"]
        constraints = [models.UniqueConstraint(fields=["city", "slug"], name="district_once_per_city")]

    def __str__(self):
        return f"{self.name_ar} ({self.city_id})"
