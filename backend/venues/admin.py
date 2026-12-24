from django.contrib import admin

from notifications.models import NoticeKind
from notifications.service import notify
from venues.models import Venue, VenuePhoto, VenueReview, VenueStaff, VenueState


class PhotoInline(admin.TabularInline):
    model = VenuePhoto
    raw_id_fields = ("upload",)
    extra = 0


class StaffInline(admin.TabularInline):
    model = VenueStaff
    raw_id_fields = ("user",)
    extra = 0


@admin.register(Venue)
class VenueAdmin(admin.ModelAdmin):
    """A new pitch waits here until someone from the team approves it."""

    list_display = ("name_ar", "city", "district", "kind", "price_per_hour", "owner", "state")
    list_filter = ("state", "city", "kind", "surface")
    search_fields = ("name_ar", "name_en", "owner__name", "phone")
    raw_id_fields = ("owner",)
    inlines = [PhotoInline, StaffInline]
    actions = ("approve", "pause")

    @admin.action(description="الموافقة على الملاعب المحددة")
    def approve(self, request, queryset):
        for venue in queryset.exclude(state=VenueState.ACTIVE):
            venue.state = VenueState.ACTIVE
            venue.save()
            notify(
                venue.owner_id,
                NoticeKind.BOOKING,
                f"تمت الموافقة على {venue.name_ar}، وأصبح يستقبل الحجوزات",
                f"{venue.name_en or venue.name_ar} was approved and takes bookings now",
                ref_type="venue",
                ref=venue.id,
            )

    @admin.action(description="إيقاف الملاعب المحددة مؤقتاً")
    def pause(self, request, queryset):
        queryset.update(state=VenueState.PAUSED)


@admin.register(VenueReview)
class ReviewAdmin(admin.ModelAdmin):
    list_display = ("venue", "user", "stars", "text", "created_at")
    list_filter = ("stars", "venue")
    raw_id_fields = ("user", "venue")
