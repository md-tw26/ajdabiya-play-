"""Settings for the AjdabiyaPlay server.

Everything that changes between your computer and the live server comes from
environment variables (see `.env.example`). Nothing secret is written here.
"""

import os
import warnings
from datetime import timedelta
from pathlib import Path

import environ

from config.database_url import supabase_project, tidy

BASE_DIR = Path(__file__).resolve().parent.parent

env = environ.Env()
environ.Env.read_env(BASE_DIR / ".env")

DEBUG = env.bool("DEBUG", default=False)
# A trial on the internet: guarded like a live server, but with sample data,
# test cards, and sign-up codes that the app itself shows, so people can try
# everything before there is an SMS company. Anyone can enter it: never keep
# real people or real money there.
TRIAL = env.bool("TRIAL", default=False)
TRYING = DEBUG or TRIAL

SECRET_KEY = env("SECRET_KEY", default="dev-only-not-secret" if DEBUG else environ.Env.NOTSET)
# Render (render.com) tells the server its own name.
hosted_as = env("RENDER_EXTERNAL_HOSTNAME", default="")
ALLOWED_HOSTS = env.list("ALLOWED_HOSTS", default=["*"] if DEBUG else [hosted_as] if hosted_as else [])

# Where people open the app in a browser, if it lives apart from this server.
WEB_APP_URL = env("WEB_APP_URL", default="").rstrip("/")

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
    "core.middleware.AtTheDoor",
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

# In small letters, so that it is not a setting: it has the password in it.
# The password can also come by itself; `env` would read a "$" in it as a name.
database_url = tidy(env("DATABASE_URL", default=""), os.environ.get("DATABASE_PASSWORD", ""))
if database_url:
    DATABASES = {"default": env.db_url_config(database_url)}
elif DEBUG:
    # Nothing configured on a developer's computer: run a private PostgreSQL
    # from the project folder, so there is nothing to install.
    from config.embedded_db import embedded_database

    DATABASES = {"default": embedded_database(BASE_DIR / ".data" / "postgres")}
else:
    raise environ.ImproperlyConfigured("Set DATABASE_URL to your PostgreSQL server.")

db = DATABASES["default"]
db.setdefault("OPTIONS", {})
# Supabase's shared pooler, port 5432 ("session") or 6543 ("transaction").
pooler = ".pooler.supabase.com" in str(db.get("HOST", ""))
if str(db.get("PORT", "")) == "6543":
    db["DISABLE_SERVER_SIDE_CURSORS"] = True
# PostgreSQL's JIT compiler is for long reports. On the short queries of an app
# it costs far more than it saves (50 ms on a 1 ms query). A pooler takes no
# start-up options; there `manage.py live` sets the same on the database's user.
if options := env("DB_OPTIONS", default="" if pooler else "-c jit=off"):
    db["OPTIONS"]["options"] = options
if not DEBUG:
    # Keeps a quiet connection known to whatever stands between the two machines.
    for key, value in {"keepalives_idle": 60, "keepalives_interval": 10, "keepalives_count": 3}.items():
        db["OPTIONS"].setdefault(key, value)
    # Asks before every use whether the connection still lives. Next door that
    # costs nothing, and the database may restart whenever it likes.
    db["CONN_HEALTH_CHECKS"] = str(db.get("HOST", "")).startswith("/")
# Requests share a few open connections. Opening one takes several trips to the
# database, which is slow when it is in another building.
db["CONN_MAX_AGE"] = 0
if pool := env.int("DB_POOL", default=0 if DEBUG else 8):
    db["OPTIONS"]["pool"] = {"min_size": 1, "max_size": pool, "timeout": 15, "max_idle": 300}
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
# The header in which the host in front of this server puts the visitor's own
# address, such as CF-Connecting-IP. Empty: see NUM_PROXIES.
CLIENT_IP_HEADER = env("CLIENT_IP_HEADER", default="")

# --------------------------------------------------------------- accounts ----

AUTH_USER_MODEL = "accounts.User"
AUTHENTICATION_BACKENDS = ["accounts.backends.IdentifierBackend"]
PASSWORD_HASHERS = [
    "accounts.hashers.Argon2",
    "django.contrib.auth.hashers.PBKDF2PasswordHasher",
]
AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "accounts.passwords.LettersAndDigitsValidator"},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
]

ACCESS_TOKEN_LIFE = timedelta(minutes=env.int("ACCESS_TOKEN_MINUTES", default=60))
REFRESH_TOKEN_LIFE = timedelta(days=env.int("REFRESH_TOKEN_DAYS", default=60))

# One-time codes. While trying things out every code is OTP_FIXED_CODE, so no
# SMS company is needed. `manage.py check --deploy` refuses it on a live server.
OTP_FIXED_CODE = env("OTP_FIXED_CODE", default="123456" if TRYING else "")
SMS_SENDER = env("SMS_SENDER", default="accounts.sms.ConsoleSender")

# ---------------------------------------------------------------- payments ----

# The class that talks to the payment company. "sandbox" moves no real money and
# is for trying things out; "none" hides cards until a company is connected.
PAYMENT_PROVIDER = env(
    "PAYMENT_PROVIDER",
    default="wallet.providers.sandbox.SandboxProvider" if TRYING else "wallet.providers.none.NoCards",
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

# The web version is on an address of its own, and on another port while developing.
CORS_ALLOWED_ORIGINS = env.list("CORS_ALLOWED_ORIGINS", default=[WEB_APP_URL] if WEB_APP_URL else [])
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
if key := env("SUPABASE_SECRET_KEY", default="").strip():
    # Photos and clips beside the database, in Supabase Storage.
    STORAGES["default"] = {
        "BACKEND": "uploads.supabase.SupabaseStorage",
        "OPTIONS": {
            "url": env("SUPABASE_URL", default=supabase_project(database_url)).rstrip("/"),
            "key": key,
            "bucket": env("SUPABASE_BUCKET", default="play"),
        },
    }
elif env("S3_BUCKET", default=""):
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
MAX_VIDEO_BYTES = 50 * 1024 * 1024  # as much as Supabase takes for free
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
CSRF_TRUSTED_ORIGINS = env.list("CSRF_TRUSTED_ORIGINS", default=[f"https://{hosted_as}"] if hosted_as else [])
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
