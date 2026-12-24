from django.contrib.auth.backends import ModelBackend

from accounts import lookup


class IdentifierBackend(ModelBackend):
    """Lets the admin site accept a phone number, an email or a username."""

    def authenticate(self, request, username=None, password=None, **kwargs):
        user = lookup.by_identifier(username or kwargs.get("phone") or "")
        if user and user.check_password(password or "") and self.user_can_authenticate(user):
            return user
        return None
