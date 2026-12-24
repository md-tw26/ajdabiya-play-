"""One shape for every error the app can receive.

    {"error": {"code": "slot_taken", "message": "…", "retry_after": 30, "fields": {…}}}

The app decides what to say from `code`; `message` is for developers.
"""

import logging

from django.core.exceptions import PermissionDenied
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError
from django.http import Http404
from rest_framework import exceptions
from rest_framework.response import Response

log = logging.getLogger(__name__)


class ApiError(Exception):
    """Raised by the rules in `services.py`; becomes a clean answer for the app."""

    def __init__(self, code: str, message: str = "", status: int = 400, **extra):
        super().__init__(message or code)
        self.code = code
        self.message = message or code.replace("_", " ")
        self.status = status
        self.extra = extra


def not_found(what: str = "item") -> ApiError:
    return ApiError("not_found", f"This {what} does not exist or was removed.", 404)


def forbidden(message: str = "You are not allowed to do this.") -> ApiError:
    return ApiError("forbidden", message, 403)


def conflict(code: str, message: str = "", **extra) -> ApiError:
    return ApiError(code, message, 409, **extra)


def _body(code, message, status, headers=None, **extra):
    return Response({"error": {"code": code, "message": message, **extra}}, status=status, headers=headers)


def exception_handler(error, context):
    if isinstance(error, ApiError):
        return _body(error.code, error.message, error.status, **error.extra)
    if isinstance(error, Http404):
        return _body("not_found", "Not found.", 404)
    if isinstance(error, exceptions.ValidationError):
        return _body("invalid", "Some fields are not valid.", 400, fields=error.detail)
    if isinstance(error, DjangoValidationError):
        return _body("invalid", "; ".join(error.messages), 400)
    if isinstance(error, exceptions.Throttled):
        wait = int(error.wait or 1) + 1
        return _body("too_many_requests", "Slow down.", 429, {"Retry-After": str(wait)}, retry_after=wait)
    if isinstance(error, exceptions.NotAuthenticated):
        return _body("sign_in_required", "Sign in first.", 401)
    if isinstance(error, exceptions.AuthenticationFailed):
        return _body(getattr(error, "code_for_app", "session_ended"), str(error.detail), 401)
    if isinstance(error, (exceptions.PermissionDenied, PermissionDenied)):
        return _body("forbidden", "You are not allowed to do this.", 403)
    if isinstance(error, exceptions.APIException):
        return _body(error.default_code, str(error.detail), error.status_code)
    if isinstance(error, IntegrityError):
        # Two requests raced and the database kept the first one.
        log.warning("integrity error at %s: %s", context["request"].path, error)
        return _body("conflict", "Someone else got there first. Refresh and try again.", 409)
    return None  # A bug: let Django log it and answer 500.
