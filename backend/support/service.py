from django.db import transaction

from accounts.models import User
from core.errors import ApiError
from notifications.models import NoticeKind
from notifications.service import notify
from support.models import Ticket, TicketState

FIRST_NUMBER = 1041
MOST_OPEN = 20


@transaction.atomic
def submit(user: User, form: dict) -> Ticket:
    if user.tickets.exclude(state=TicketState.RESOLVED).count() >= MOST_OPEN:
        raise ApiError("too_many_tickets", "Wait for an answer to your open requests.", 429)
    if form["report"] and form["target_id"]:
        same = user.tickets.filter(
            report=True, target_type=form["target_type"], target_id=form["target_id"]
        ).exclude(state=TicketState.RESOLVED)
        if same.exists():
            return same.first()
    # Numbers follow each other; the lock keeps two people from getting one.
    last = Ticket.objects.select_for_update().order_by("-number").first()
    number = (last.number + 1) if last else FIRST_NUMBER
    return Ticket.objects.create(user=user, number=number, **form)


def tell_progress(ticket: Ticket) -> None:
    """Called from the admin site when the team moves a request forward."""
    name_ar = "بلاغك" if ticket.report else "طلبك"
    name_en = "report" if ticket.report else "request"
    lines = {
        TicketState.WORKING: (
            f"بدأنا العمل على {name_ar} T-{ticket.number}",
            f"We are working on your {name_en} T-{ticket.number}",
        ),
        TicketState.RESOLVED: (
            f"أُغلق {name_ar} T-{ticket.number}",
            f"Your {name_en} T-{ticket.number} was closed",
        ),
    }
    if ticket.state in lines:
        ar, en = lines[ticket.state]
        if ticket.reply:
            ar, en = f"{ar}: {ticket.reply[:140]}", f"{en}: {ticket.reply[:140]}"
        notify(ticket.user_id, NoticeKind.SYSTEM, ar, en, ref_type="ticket", ref=ticket.id)
