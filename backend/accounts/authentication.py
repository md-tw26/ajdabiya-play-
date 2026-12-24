from drf_spectacular.extensions import OpenApiAuthenticationExtension
from rest_framework.authentication import BaseAuthentication
from rest_framework.exceptions import AuthenticationFailed

from accounts import tokens


class AccessEnded(AuthenticationFailed):
    code_for_app = "access_expired"


class SessionTokenAuthentication(BaseAuthentication):
    """Reads `Authorization: Bearer <access key>` and finds the session."""

    def authenticate(self, request):
        kind, _, key = request.headers.get("Authorization", "").partition(" ")
        if kind.lower() != "bearer" or not key:
            return None
        session = tokens.session_for(key.strip())
        if session is None:
            raise AccessEnded("This access key ended. Refresh it.")
        return session.user, session

    def authenticate_header(self, request):
        return "Bearer"  # so the answer is 401, not 403


class _Docs(OpenApiAuthenticationExtension):
    target_class = SessionTokenAuthentication
    name = "accessKey"

    def get_security_definition(self, auto_schema):
        return {"type": "http", "scheme": "bearer"}
