"""Settings for the AjdabiyaPlay server.

Everything that changes between your computer and the live server comes from
environment variables (see `.env.example`). Nothing secret is written here.
"""

import warnings
from datetime import timedelta
from pathlib import Path

import environ

BASE_DIR = Path(__file__).resolve().parent.parent

env = environ.Env()
environ.Env.read_env(BASE_DIR / ".env")

DEBUG = env.bool("DEBUG", default=False)
SECRET_KEY = env("SECRET_KEY", default="dev-only-not-secret" if DEBUG else environ.Env.NOTSET)
ALLOWED_HOSTS = env.list("ALLOWED_HOSTS", default=["*"] if DEBUG else [])

# ------------------------------------------------------------------- apps ----

INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "django.contrib.postgres",
    "corsheaders",
    "rest_framework",
    "drf_spectacular",
    "channels",
    "core",
    "accounts",
    "uploads",
    "social",
    "venues",
    "wallet",
    "bookings",
    "teams",
    "matches",
    "tournaments",
    "chat",
    "notifications",
    "support",
]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "whitenoise.middleware.WhiteNoiseMiddleware",
    "corsheaders.middleware.CorsMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "config.urls"
ASGI_APPLICATION = "config.asgi.application"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [BASE_DIR / "templates"],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
            ],
        },
    },
]

# --------------------------------------------------------------- database ----

if env("DATABASE_URL", default=""):
    DATABASES = {"default": env.db("DATABASE_URL")}
elif DEBUG:
    # Nothing configured on a developer's computer: run a private PostgreSQL
    # from the project folder, so there is nothing to install.
    from config.embedded_db import embedded_database

    DATABASES = {"default": embedded_database(BASE_DIR / ".data" / "postgres")}
else:
    raise environ.ImproperlyConfigured("Set DATABASE_URL to your PostgreSQL server.")

DATABASES["default"]["CONN_MAX_AGE"] = env.int("CONN_MAX_AGE", default=0 if DEBUG else 60)
DATABASES["default"]["CONN_HEALTH_CHECKS"] = True
# PostgreSQL's JIT compiler is for long reports. On the short queries of an app
# it costs far more than it saves (50 ms on a 1 ms query). Leave DB_OPTIONS empty
# behind a pooler that refuses start-up options.
if options := env("DB_OPTIONS", default="-c jit=off"):
    DATABASES["default"].setdefault("OPTIONS", {})["options"] = options
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

# ------------------------------------------------ cache and live messages ----

REDIS_URL = env("REDIS_URL", default="")

if REDIS_URL:
    CACHES = {"default": {"BACKEND": "django.core.cache.backends.redis.RedisCache", "LOCATION": REDIS_URL}}
    CHANNEL_LAYERS = {
        "default": {"BACKEND": "channels_redis.core.RedisChannelLayer", "CONFIG": {"hosts": [REDIS_URL]}}
    }
else:
    # One process only: fine on a developer's computer, not on a live server.
    CACHES = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache"}}
    CHANNEL_LAYERS = {"default": {"BACKEND": "channels.layers.InMemoryChannelLayer"}}

# Timed work (expired holds, reminders): inside the server while developing, in
# its own process (`manage.py run_jobs`) on a live server.
JOBS_IN_SERVER = env.bool("JOBS_IN_SERVER", default=DEBUG)

# --------------------------------------------------------------- accounts ----

AUTH_USER_MODEL = "accounts.User"
AUTHENTICATION_BACKENDS = ["accounts.backends.IdentifierBackend"]
PASSWORD_HASHERS = [
    "django.contrib.auth.hashers.Argon2PasswordHasher",
    "django.contrib.auth.hashers.PBKDF2PasswordHasher",
]
AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "accounts.passwords.LettersAndDigitsValidator"},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
]

ACCESS_TOKEN_LIFE = timedelta(minutes=env.int("ACCESS_TOKEN_MINUTES", default=60))
REFRESH_TOKEN_LIFE = timedelta(days=env.int("REFRESH_TOKEN_DAYS", default=60))

# One-time codes. While DEBUG is on every code is OTP_FIXED_CODE, so you can
# try the app without an SMS provider. `manage.py check --deploy` refuses it.
OTP_FIXED_CODE = env("OTP_FIXED_CODE", default="123456" if DEBUG else "")
SMS_SENDER = env("SMS_SENDER", default="accounts.sms.ConsoleSender")

# ---------------------------------------------------------------- payments ----

# The class that talks to the payment company. "sandbox" moves no real money and
# is for trying things out; "none" hides cards until a company is connected.
PAYMENT_PROVIDER = env(
    "PAYMENT_PROVIDER",
    default="wallet.providers.sandbox.SandboxProvider" if DEBUG else "wallet.providers.none.NoCards",
)
PAYMENT_SETTINGS = env.json("PAYMENT_SETTINGS", default={})

# -------------------------------------------------------------- push alerts ----

# Path of the Firebase service-account file. Empty: alerts reach the open app
# through the live connection only.
FCM_CREDENTIALS_FILE = env("FCM_CREDENTIALS_FILE", default="")

# -------------------------------------------------------------------- API ----

REST_FRAMEWORK = {
    "DEFAULT_AUTHENTICATION_CLASSES": ["accounts.authentication.SessionTokenAuthentication"],
    "DEFAULT_PERMISSION_CLASSES": ["rest_framework.permissions.IsAuthenticated"],
    "DEFAULT_RENDERER_CLASSES": ["rest_framework.renderers.JSONRenderer"],
    "DEFAULT_PARSER_CLASSES": ["rest_framework.parsers.JSONParser"],
    "DEFAULT_SCHEMA_CLASS": "core.schema.DocstringSchema",
    "EXCEPTION_HANDLER": "core.errors.exception_handler",
    "DEFAULT_THROTTLE_CLASSES": ["core.throttles.UserBurst", "core.throttles.GuestBurst"],
    "DEFAULT_THROTTLE_RATES": {
        "user": env("RATE_USER", default="240/min"),
        "anon": env("RATE_GUEST", default="120/min"),
        "auth": env("RATE_AUTH", default="20/min"),
        "code": env("RATE_CODE", default="6/hour"),
        "write": env("RATE_WRITE", default="60/min"),
        "upload": env("RATE_UPLOAD", default="60/hour"),
    },
    "NUM_PROXIES": env.int("NUM_PROXIES", default=0),
    "TEST_REQUEST_DEFAULT_FORMAT": "json",
}

SPECTACULAR_SETTINGS = {
    "TITLE": "AjdabiyaPlay API",
    "DESCRIPTION": "The server behind the AjdabiyaPlay app.",
    "VERSION": "1.0.0",
    "SERVE_INCLUDE_SCHEMA": False,
    # On a live server only the team sees the API page, signed in at /admin/.
    "SERVE_PERMISSIONS": [f"rest_framework.permissions.{'AllowAny' if DEBUG else 'IsAdminUser'}"],
    "SERVE_AUTHENTICATION": ["rest_framework.authentication.SessionAuthentication"],
    "SCHEMA_PATH_PREFIX": r"/api/v1/",
}

# The Flutter web build runs on another port while developing.
CORS_ALLOWED_ORIGINS = env.list("CORS_ALLOWED_ORIGINS", default=[])
if DEBUG:
    CORS_ALLOWED_ORIGIN_REGEXES = [r"^http://(localhost|127\.0\.0\.1)(:\d+)?$"]

# ------------------------------------------------------------------- files ----

STATIC_URL = "/static/"
STATIC_ROOT = BASE_DIR / ".data" / "static"
MEDIA_URL = "/media/"
MEDIA_ROOT = Path(env("MEDIA_ROOT", default=str(BASE_DIR / ".data" / "media")))

STORAGES = {
    "default": {"BACKEND": "django.core.files.storage.FileSystemStorage"},
    "staticfiles": {"BACKEND": "whitenoise.storage.CompressedStaticFilesStorage"},
}
if env("S3_BUCKET", default=""):
    # Any S3-compatible storage: AWS, Cloudflare R2, Backblaze, MinIO.
    STORAGES["default"] = {
        "BACKEND": "storages.backends.s3.S3Storage",
        "OPTIONS": {
            "bucket_name": env("S3_BUCKET"),
            "endpoint_url": env("S3_ENDPOINT", default=None),
            "access_key": env("S3_KEY"),
            "secret_key": env("S3_SECRET"),
            "querystring_auth": False,
            "custom_domain": env("S3_PUBLIC_HOST", default=None),
        },
    }
WHITENOISE_USE_FINDERS = DEBUG
# The admin site's small files are read in one go; that is fine under ASGI.
warnings.filterwarnings("ignore", message="StreamingHttpResponse must consume synchronous")

MAX_IMAGE_BYTES = 12 * 1024 * 1024
MAX_VIDEO_BYTES = 60 * 1024 * 1024
DATA_UPLOAD_MAX_MEMORY_SIZE = 2 * 1024 * 1024
FILE_UPLOAD_MAX_MEMORY_SIZE = 5 * 1024 * 1024

# --------------------------------------------------------- language and time ----

LANGUAGE_CODE = "ar"
LANGUAGES = [("ar", "العربية"), ("en", "English")]
TIME_ZONE = "Africa/Tripoli"
USE_I18N = True
USE_TZ = True

# ---------------------------------------------------------------- security ----

SESSION_COOKIE_HTTPONLY = True
CSRF_TRUSTED_ORIGINS = env.list("CSRF_TRUSTED_ORIGINS", default=[])
SECURE_CONTENT_TYPE_NOSNIFF = True
SECURE_REFERRER_POLICY = "same-origin"
if not DEBUG:
    SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
    SECURE_SSL_REDIRECT = env.bool("HTTPS_ONLY", default=True)
    SESSION_COOKIE_SECURE = CSRF_COOKIE_SECURE = SECURE_SSL_REDIRECT
    SECURE_HSTS_SECONDS = env.int("HSTS_SECONDS", default=60 * 60 * 24 * 30) if SECURE_SSL_REDIRECT else 0
    SECURE_HSTS_INCLUDE_SUBDOMAINS = SECURE_SSL_REDIRECT
    SECURE_HSTS_PRELOAD = False

SILENCED_SYSTEM_CHECKS = [
    "security.W021",  # HSTS preload is a decision for the domain's owner
    "drf_spectacular.W001",  # only about names inside /api/docs/
]

LOGGING = {
    "version": 1,
    "disable_existing_loggers": False,
    "formatters": {"line": {"format": "%(asctime)s %(levelname)s %(name)s: %(message)s"}},
    "handlers": {"console": {"class": "logging.StreamHandler", "formatter": "line"}},
    "root": {"handlers": ["console"], "level": env("LOG_LEVEL", default="INFO")},
}
