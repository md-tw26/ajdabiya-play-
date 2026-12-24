"""Work nobody asks for: things that must happen when their time comes.

On a live server `manage.py run_jobs` does this in its own process. On a
developer's computer the server does it by itself (see `config/asgi.py`).
Every job can run twice without harm.
"""

import logging
from datetime import timedelta

from django.utils import timezone

log = logging.getLogger("jobs")
EVERY = 30  # seconds


def _forget_old_codes() -> int:
    from accounts.models import AuthSession, CodeChallenge

    week_ago = timezone.now() - timedelta(days=7)
    AuthSession.objects.filter(refresh_expires_at__lt=week_ago).delete()
    return CodeChallenge.objects.filter(created_at__lt=week_ago).delete()[0]


def _late_payments() -> int:
    """Asks the payment company about payments whose app never came back."""
    from wallet import payments
    from wallet.models import Payment, PaymentState

    a_minute_ago = timezone.now() - timedelta(minutes=1)
    waiting = Payment.objects.filter(state=PaymentState.WAITING, created_at__lt=a_minute_ago)
    ids = list(waiting.values_list("id", flat=True)[:50])
    for payment_id in ids:
        payments.refresh(payment_id)
    return len(ids)


def run_all() -> dict[str, int]:
    from bookings.service import free_expired_holds
    from matches import challenges
    from matches import service as matches
    from tournaments import service as tournaments

    jobs = {
        "late payments": _late_payments,  # before the holds they belong to are let go
        "expired holds": free_expired_holds,
        "reminders": matches.remind,
        "silent results": matches.confirm_silent_results,
        "old challenges": challenges.expire_old,
        "tournaments starting": tournaments.open_the_day,
        "old codes": _forget_old_codes,
    }
    done = {}
    for name, job in jobs.items():
        try:
            if count := job():
                done[name] = count
        except Exception:  # one job failing must not stop the others
            log.exception("job failed: %s", name)
    if done:
        log.info("done: %s", done)
    return done
