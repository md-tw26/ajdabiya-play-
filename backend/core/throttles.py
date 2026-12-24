"""Speed limits. The numbers live in settings (RATE_USER, RATE_AUTH, …)."""

from rest_framework.throttling import AnonRateThrottle, SimpleRateThrottle, UserRateThrottle


class UserBurst(UserRateThrottle):
    scope = "user"


class GuestBurst(AnonRateThrottle):
    scope = "anon"


class _PerCaller(SimpleRateThrottle):
    def get_cache_key(self, request, view):
        who = request.user.pk if request.user and request.user.is_authenticated else self.get_ident(request)
        return self.cache_format % {"scope": self.scope, "ident": who}


class AuthRate(_PerCaller):
    """Signing in and up, by address."""

    scope = "auth"


class WriteRate(_PerCaller):
    """Posting, commenting, messaging, booking."""

    scope = "write"

    def allow_request(self, request, view):
        return request.method == "GET" or super().allow_request(request, view)


class UploadRate(_PerCaller):
    scope = "upload"
