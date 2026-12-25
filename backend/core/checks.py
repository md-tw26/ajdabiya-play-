"""Refuses to go live with settings that are only for trying things out.

`python manage.py check --deploy` runs these together with Django's own."""

from django.conf import settings
from django.core.checks import Error, Tags, Warning, register


@register(Tags.security, deploy=True)
def ready_for_real_people(app_configs, **kwargs):
    problems = []
    if settings.TRIAL:
        problems.append(
            Error("TRIAL is on: anyone can enter with a sample account or the code 123456.", id="play.E004")
        )
    if settings.OTP_FIXED_CODE:
        problems.append(Error("OTP_FIXED_CODE is set: anyone could sign up with any number.", id="play.E001"))
    if settings.SMS_SENDER.endswith("ConsoleSender"):
        problems.append(
            Error("SMS_SENDER still writes codes to the log. Connect an SMS company.", id="play.E002")
        )
    if "sandbox" in settings.PAYMENT_PROVIDER:
        problems.append(
            Error("PAYMENT_PROVIDER is the sandbox: test cards would fill wallets.", id="play.E003")
        )
    if not settings.REDIS_URL:
        problems.append(Warning("Without REDIS_URL live messages work in one process only.", id="play.W001"))
    if not settings.FCM_CREDENTIALS_FILE:
        problems.append(Warning("Without FCM_CREDENTIALS_FILE closed apps get no alerts.", id="play.W002"))
    return problems
