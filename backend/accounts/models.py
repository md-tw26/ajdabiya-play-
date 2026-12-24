"""People: the account, its football profile, who follows whom, and the
devices it is signed in on."""

from django.contrib.auth.models import AbstractBaseUser, BaseUserManager, PermissionsMixin
from django.core.validators import MaxValueValidator, MinValueValidator, RegexValidator
from django.db import models
from django.db.models import F, Q
from django.db.models.functions import Lower
from django.utils import timezone

from core.models import Base, City, District
from core.text import normalize


class Role(models.TextChoices):
    PLAYER = "player", "لاعب"
    CAPTAIN = "captain", "قائد فريق"
    OWNER = "venueOwner", "صاحب ملعب"
    ORGANIZER = "organizer", "منظم بطولات"
    STAFF = "venueEmployee", "موظف ملعب"
    ADMIN = "admin", "مدير النظام"


# What a person may choose for themselves; the other two are given.
SIGN_UP_ROLES = (Role.PLAYER, Role.CAPTAIN, Role.OWNER, Role.ORGANIZER)


class Position(models.TextChoices):
    GK = "gk", "حارس مرمى"
    DEF = "def", "مدافع"
    MID = "mid", "لاعب وسط"
    FWD = "fwd", "مهاجم"


class Foot(models.TextChoices):
    RIGHT = "right", "اليمنى"
    LEFT = "left", "اليسرى"
    BOTH = "both", "كلتاهما"


class Level(models.TextChoices):
    BEGINNER = "beginner", "مبتدئ"
    INTERMEDIATE = "intermediate", "متوسط"
    ADVANCED = "advanced", "متقدم"
    PRO = "pro", "محترف"


class MessagePolicy(models.TextChoices):
    EVERYONE = "everyone", "الجميع"
    FOLLOWERS = "followers", "من يتابعهم"
    NOBODY = "nobody", "لا أحد"


username_rule = RegexValidator(r"^[a-zA-Z][a-zA-Z0-9_.]{2,19}\Z", "اسم مستخدم غير صالح")


class UserManager(BaseUserManager):
    def create_user(self, phone, password=None, **fields):
        user = self.model(phone=phone, **fields)
        user.set_password(password)
        user.save(using=self._db)
        return user

    def create_superuser(self, phone, password=None, **fields):
        fields.setdefault("name", "Admin")
        return self.create_user(
            phone, password, role=Role.ADMIN, is_staff=True, is_superuser=True, profile_done=True, **fields
        )


class User(AbstractBaseUser, PermissionsMixin, Base):
    phone = models.CharField("الهاتف", max_length=16, unique=True, null=True, blank=True)
    email = models.EmailField("البريد الإلكتروني", null=True, blank=True)
    username = models.CharField(
        "اسم المستخدم", max_length=20, null=True, blank=True, validators=[username_rule]
    )
    name = models.CharField("الاسم", max_length=60)
    name_en = models.CharField("الاسم بالإنجليزية", max_length=60, blank=True)
    role = models.CharField("نوع الحساب", max_length=16, choices=Role, default=Role.PLAYER)

    # The football profile.
    bio = models.CharField("نبذة", max_length=200, blank=True)
    city = models.ForeignKey(City, models.PROTECT, null=True, blank=True, verbose_name="المدينة")
    district = models.ForeignKey(District, models.SET_NULL, null=True, blank=True, verbose_name="الحي")
    position = models.CharField("المركز", max_length=3, choices=Position, default=Position.MID)
    foot = models.CharField("القدم المفضلة", max_length=5, choices=Foot, default=Foot.RIGHT)
    level = models.CharField("المستوى", max_length=12, choices=Level, default=Level.INTERMEDIATE)
    number = models.PositiveSmallIntegerField(
        "رقم القميص", default=10, validators=[MinValueValidator(1), MaxValueValidator(99)]
    )
    looking_for_team = models.BooleanField("يبحث عن فريق", default=False)
    avatar = models.ForeignKey(
        "uploads.Upload", models.SET_NULL, null=True, blank=True, related_name="+", verbose_name="الصورة"
    )
    verified = models.BooleanField("حساب موثّق", default=False)
    profile_done = models.BooleanField("أكمل ملفه", default=False)

    # Privacy and alerts, as chosen in Settings.
    private_account = models.BooleanField("حساب خاص", default=False)
    show_online = models.BooleanField("يُظهر حالة الاتصال", default=True)
    show_stats = models.BooleanField("يُظهر إحصائياته", default=True)
    message_policy = models.CharField(
        "من يراسله", max_length=10, choices=MessagePolicy, default=MessagePolicy.EVERYONE
    )
    push_likes = models.BooleanField(default=True)
    push_comments = models.BooleanField(default=True)
    push_matches = models.BooleanField(default=True)
    push_bookings = models.BooleanField(default=True)
    push_news = models.BooleanField(default=False)
    language = models.CharField("اللغة", max_length=2, default="ar")

    is_active = models.BooleanField("نشط", default=True)
    is_staff = models.BooleanField("يدخل لوحة الإدارة", default=False)
    last_seen_at = models.DateTimeField("آخر ظهور", null=True, blank=True)
    deleted_at = models.DateTimeField("حُذف في", null=True, blank=True, editable=False)
    search_text = models.TextField(editable=False, default="")

    USERNAME_FIELD = "phone"
    REQUIRED_FIELDS = ["name"]

    objects = UserManager()

    class Meta:
        verbose_name = "مستخدم"
        verbose_name_plural = "المستخدمون"
        ordering = ["-id"]
        constraints = [
            # "Ahmed" and "ahmed" are the same handle, and so are two emails.
            models.UniqueConstraint(Lower("username"), name="username_unique_any_case"),
            models.UniqueConstraint(Lower("email"), name="email_unique_any_case"),
            models.CheckConstraint(condition=Q(number__gte=1, number__lte=99), name="shirt_number_1_to_99"),
        ]

    def __str__(self):
        return f"{self.name} (@{self.username})" if self.username else self.name

    def save(self, *args, **kwargs):
        self.search_text = normalize(self.name, self.name_en, self.username)
        fields = kwargs.get("update_fields")
        if fields is not None and {"name", "name_en", "username"} & set(fields):
            kwargs["update_fields"] = {*fields, "search_text"}
        super().save(*args, **kwargs)

    @property
    def is_guest(self):
        return False


class PlayerStats(models.Model):
    """A player's numbers. `earlier` holds seasons from before the app; the
    rest is worked out from confirmed results (see matches/stats.py)."""

    user = models.OneToOneField(User, models.CASCADE, primary_key=True, related_name="stats")
    matches = models.PositiveIntegerField("مباريات", default=0)
    goals = models.PositiveIntegerField("أهداف", default=0)
    assists = models.PositiveIntegerField("تمريرات حاسمة", default=0)
    mvp = models.PositiveIntegerField("نجم المباراة", default=0)
    wins = models.PositiveIntegerField("فوز", default=0)
    draws = models.PositiveIntegerField("تعادل", default=0)
    losses = models.PositiveIntegerField("خسارة", default=0)
    clean_sheets = models.PositiveIntegerField("شباك نظيفة", default=0)
    rating = models.FloatField("متوسط التقييم", default=0)
    form = models.JSONField("آخر النتائج", default=list, blank=True)
    goals_by_month = models.JSONField("الأهداف شهرياً", default=list, blank=True)
    earlier = models.JSONField("إحصاءات سابقة", default=dict, blank=True)

    class Meta:
        verbose_name = "إحصائيات لاعب"
        verbose_name_plural = "إحصائيات اللاعبين"


# ---------------------------------------------------------- relationships ----


class FollowState(models.TextChoices):
    ACCEPTED = "accepted", "متابَع"
    PENDING = "pending", "بانتظار الموافقة"


class Follow(models.Model):
    follower = models.ForeignKey(User, models.CASCADE, related_name="following_links")
    followed = models.ForeignKey(User, models.CASCADE, related_name="follower_links")
    state = models.CharField(max_length=8, choices=FollowState, default=FollowState.ACCEPTED)
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "متابعة"
        verbose_name_plural = "المتابعات"
        constraints = [
            models.UniqueConstraint(fields=["follower", "followed"], name="follow_once"),
            models.CheckConstraint(condition=~Q(follower=F("followed")), name="no_self_follow"),
        ]
        indexes = [models.Index(fields=["followed", "state"])]


class Block(models.Model):
    blocker = models.ForeignKey(User, models.CASCADE, related_name="blocks_made")
    blocked = models.ForeignKey(User, models.CASCADE, related_name="blocks_received")
    created_at = models.DateTimeField(default=timezone.now)

    class Meta:
        verbose_name = "حظر"
        verbose_name_plural = "حالات الحظر"
        constraints = [
            models.UniqueConstraint(fields=["blocker", "blocked"], name="block_once"),
            models.CheckConstraint(condition=~Q(blocker=F("blocked")), name="no_self_block"),
        ]


# ------------------------------------------------------------ signing in ----


class AuthSession(Base):
    """One signed-in device. Only fingerprints (SHA-256) of the two tokens are
    kept, so a copy of the database cannot be used to sign in."""

    user = models.ForeignKey(User, models.CASCADE, related_name="auth_sessions", verbose_name="المستخدم")
    device = models.CharField("الجهاز", max_length=80, blank=True)
    platform = models.CharField("النظام", max_length=20, blank=True)
    ip = models.GenericIPAddressField("العنوان", null=True, blank=True)
    access_hash = models.CharField(max_length=64, unique=True, editable=False)
    access_expires_at = models.DateTimeField(editable=False)
    refresh_hash = models.CharField(max_length=64, unique=True, editable=False)
    previous_refresh_hash = models.CharField(max_length=64, blank=True, db_index=True, editable=False)
    refreshed_at = models.DateTimeField(default=timezone.now, editable=False)
    refresh_expires_at = models.DateTimeField(editable=False)
    last_active_at = models.DateTimeField("آخر نشاط", default=timezone.now)
    revoked_at = models.DateTimeField("أُنهيت في", null=True, blank=True)
    push_token = models.CharField(max_length=300, blank=True, editable=False)

    class Meta:
        verbose_name = "جلسة"
        verbose_name_plural = "الجلسات"
        ordering = ["-last_active_at"]
        indexes = [models.Index(fields=["user", "revoked_at"])]

    def __str__(self):
        return f"{self.user} · {self.device}"


class CodePurpose(models.TextChoices):
    SIGN_UP = "signUp", "تسجيل"
    RESET = "reset", "استعادة كلمة المرور"


class CodeChallenge(Base):
    """A one-time code that was sent and is waiting to be typed back."""

    purpose = models.CharField(max_length=6, choices=CodePurpose)
    phone = models.CharField(max_length=16)
    user = models.ForeignKey(User, models.CASCADE, null=True, blank=True)
    form = models.JSONField(default=dict)  # what the sign-up form asked for, password already hashed
    code_hash = models.CharField(max_length=64)
    sent_at = models.DateTimeField(default=timezone.now)
    expires_at = models.DateTimeField()
    wrong_tries = models.PositiveSmallIntegerField(default=0)
    times_sent = models.PositiveSmallIntegerField(default=1)
    used_at = models.DateTimeField(null=True)

    class Meta:
        verbose_name = "رمز تحقق"
        verbose_name_plural = "رموز التحقق"
        indexes = [models.Index(fields=["phone", "created_at"])]


class SignInGuard(models.Model):
    """Counts wrong passwords for one phone, email or username."""

    key = models.CharField(max_length=254, primary_key=True)
    failures = models.PositiveSmallIntegerField(default=0)
    rounds = models.PositiveSmallIntegerField(default=0)
    locked_until = models.DateTimeField(null=True)
    updated_at = models.DateTimeField(auto_now=True)
