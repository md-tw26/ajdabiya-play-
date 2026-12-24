from django.contrib.postgres.fields import ArrayField
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import F, Q
from django.utils import timezone

from accounts.models import User
from core.models import Base, City, District
from core.text import normalize


class VenueType(models.TextChoices):
    FIVE = "five", "خماسي"
    SEVEN = "seven", "سباعي"
    ELEVEN = "eleven", "ملعب كامل"


PLAYERS = {VenueType.FIVE: 10, VenueType.SEVEN: 14, VenueType.ELEVEN: 22}


class Surface(models.TextChoices):
    ARTIFICIAL = "artificial", "عشب صناعي"
    NATURAL = "natural", "عشب طبيعي"
    INDOOR = "indoor", "مغطى"


class Facility(models.TextChoices):
    LIGHTING = "lighting", "إضاءة ليلية"
    PARKING = "parking", "موقف سيارات"
    LOCKERS = "lockers", "غرف تبديل"
    CAFE = "cafe", "كافتيريا"
    WATER = "water", "مياه شرب"
    FIRST_AID = "firstAid", "إسعافات أولية"
    SEATING = "seating", "مدرجات"
    WIFI = "wifi", "واي فاي"


class VenueState(models.TextChoices):
    PENDING = "pending", "بانتظار الموافقة"
    ACTIVE = "active", "يستقبل الحجوزات"
    PAUSED = "paused", "متوقف مؤقتاً"


class Venue(Base):
    owner = models.ForeignKey(User, models.PROTECT, related_name="venues", verbose_name="المالك")
    name_ar = models.CharField("الاسم بالعربية", max_length=60)
    name_en = models.CharField("الاسم بالإنجليزية", max_length=60, blank=True)
    city = models.ForeignKey(City, models.PROTECT, related_name="venues", verbose_name="المدينة")
    district = models.ForeignKey(
        District, models.SET_NULL, null=True, blank=True, related_name="venues", verbose_name="الحي"
    )
    kind = models.CharField("الحجم", max_length=6, choices=VenueType, default=VenueType.FIVE)
    surface = models.CharField("الأرضية", max_length=10, choices=Surface, default=Surface.ARTIFICIAL)
    price_per_hour = models.PositiveIntegerField("سعر الساعة (د.ل)", validators=[MinValueValidator(1)])
    facilities = ArrayField(
        models.CharField(max_length=9, choices=Facility), default=list, blank=True, verbose_name="المرافق"
    )
    # Hours in local time. A closing hour of 26 means 2 a.m. the next day.
    open_hour = models.PositiveSmallIntegerField("يفتح الساعة", default=16)
    close_hour = models.PositiveSmallIntegerField("يغلق الساعة", default=24)
    phone = models.CharField("الهاتف", max_length=20, blank=True)
    about_ar = models.TextField("نبذة بالعربية", max_length=600, blank=True)
    about_en = models.TextField("نبذة بالإنجليزية", max_length=600, blank=True)
    latitude = models.FloatField("خط العرض", null=True, blank=True)
    longitude = models.FloatField("خط الطول", null=True, blank=True)
    art = models.PositiveSmallIntegerField("رسمة بديلة", default=0)
    state = models.CharField("الحالة", max_length=7, choices=VenueState, default=VenueState.PENDING)
    search_text = models.TextField(editable=False, default="")

    class Meta:
        verbose_name = "ملعب"
        verbose_name_plural = "الملاعب"
        ordering = ["name_ar"]
        constraints = [
            models.CheckConstraint(
                condition=Q(open_hour__lte=23, close_hour__gt=F("open_hour"), close_hour__lte=30),
                name="venue_opening_hours_make_sense",
            ),
        ]

    def __str__(self):
        return self.name_ar

    @property
    def players(self) -> int:
        return PLAYERS[self.kind]

    def save(self, *args, **kwargs):
        district = self.district
        self.search_text = normalize(
            self.name_ar, self.name_en, district and district.name_ar, district and district.name_en
        )
        super().save(*args, **kwargs)


class VenuePhoto(models.Model):
    venue = models.ForeignKey(Venue, models.CASCADE, related_name="photos")
    upload = models.ForeignKey("uploads.Upload", models.CASCADE, related_name="+", verbose_name="الصورة")
    position = models.PositiveSmallIntegerField("الترتيب", default=0)

    class Meta:
        verbose_name = "صورة ملعب"
        verbose_name_plural = "صور الملاعب"
        ordering = ["position", "id"]


class VenueStaff(models.Model):
    """People who run the pitch's day for its owner."""

    venue = models.ForeignKey(Venue, models.CASCADE, related_name="staff")
    user = models.ForeignKey(User, models.CASCADE, related_name="staff_of", verbose_name="الموظف")
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "موظف ملعب"
        verbose_name_plural = "موظفو الملاعب"
        constraints = [models.UniqueConstraint(fields=["venue", "user"], name="staff_once_per_venue")]


class VenueFavorite(models.Model):
    venue = models.ForeignKey(Venue, models.CASCADE, related_name="favorites")
    user = models.ForeignKey(User, models.CASCADE, related_name="+")

    class Meta:
        constraints = [models.UniqueConstraint(fields=["venue", "user"], name="favorite_once")]


class VenueReview(Base):
    """One review per player per pitch, and only after playing there."""

    venue = models.ForeignKey(Venue, models.CASCADE, related_name="reviews", verbose_name="الملعب")
    user = models.ForeignKey(User, models.CASCADE, related_name="+", verbose_name="اللاعب")
    stars = models.PositiveSmallIntegerField(
        "النجوم", validators=[MinValueValidator(1), MaxValueValidator(5)]
    )
    text = models.CharField("النص", max_length=500, blank=True)

    class Meta:
        verbose_name = "تقييم ملعب"
        verbose_name_plural = "تقييمات الملاعب"
        ordering = ["-id"]
        constraints = [
            models.UniqueConstraint(fields=["venue", "user"], name="review_once_per_venue"),
            models.CheckConstraint(condition=Q(stars__gte=1, stars__lte=5), name="stars_1_to_5"),
        ]
