"""The only place that changes a wallet's balance."""

from django.db import IntegrityError, transaction

from accounts.models import User
from core.errors import ApiError, conflict
from realtime import live
from wallet.models import EntryKind, LedgerEntry, Wallet


@transaction.atomic
def move(
    user: User, amount: int, kind: EntryKind, ar: str, en: str, *, once_key: str, ref: str = ""
) -> LedgerEntry:
    """Adds (`amount` > 0) or takes (`amount` < 0) whole dinars.

    The wallet's row is locked first, so two payments at the same moment are
    done one after the other and the second sees what the first left. The same
    `once_key` moves money once, however many times it is asked."""
    Wallet.objects.get_or_create(user=user)
    wallet = Wallet.objects.select_for_update().get(user=user)
    done = LedgerEntry.objects.filter(once_key=once_key).first()
    if done:
        return done
    after = wallet.balance + amount
    if after < 0:
        raise conflict("insufficient_funds", "The wallet does not hold enough.", balance=wallet.balance)
    wallet.balance = after
    wallet.save(update_fields=["balance"])
    try:
        with transaction.atomic():
            entry = LedgerEntry.objects.create(
                wallet=wallet,
                kind=kind,
                amount=amount,
                balance_after=after,
                title_ar=ar[:120],
                title_en=en[:120],
                ref=ref,
                once_key=once_key,
            )
    except IntegrityError as race:
        raise ApiError("conflict", "This was already paid.", 409) from race
    live.changed("wallet", users=[user.id])
    return entry
