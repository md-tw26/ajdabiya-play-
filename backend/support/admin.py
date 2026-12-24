from django.contrib import admin

from support.models import Ticket, TicketState
from support.service import tell_progress


@admin.register(Ticket)
class TicketAdmin(admin.ModelAdmin):
    """Questions and reports. Saving a new state or a reply tells the person."""

    list_display = ("number", "subject", "user", "report", "category", "state", "created_at")
    list_filter = ("state", "report", "category")
    search_fields = ("number", "subject", "message", "user__name", "user__phone")
    readonly_fields = (
        "number", "user", "subject", "category", "message", "report",
        "target_type", "target_id", "target_label", "created_at",
    )  # fmt: skip
    fields = (*readonly_fields, "state", "reply")
    actions = ("work_on",)

    def has_add_permission(self, request):
        return False

    def save_model(self, request, obj, form, change):
        super().save_model(request, obj, form, change)
        if {"state", "reply"} & set(form.changed_data):
            tell_progress(obj)

    @admin.action(description="بدء العمل على الطلبات المحددة")
    def work_on(self, request, queryset):
        for ticket in queryset.filter(state=TicketState.OPEN):
            ticket.state = TicketState.WORKING
            ticket.save()
            tell_progress(ticket)
