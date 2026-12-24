from django.contrib import admin

from bookings.models import Booking


@admin.register(Booking)
class BookingAdmin(admin.ModelAdmin):
    """Bookings are read here, not edited: changing one by hand would skip the
    refund and the messages. The pitch's own page in the app does that."""

    list_display = ("code", "venue", "user", "period", "state", "method", "total", "paid_at")
    list_filter = ("state", "method", "venue")
    search_fields = ("code", "user__name", "user__phone", "guest_name", "guest_phone")
    date_hierarchy = "created_at"

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False
