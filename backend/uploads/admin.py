from django.contrib import admin

from uploads.models import Upload


@admin.register(Upload)
class UploadAdmin(admin.ModelAdmin):
    list_display = ("created_at", "owner", "kind", "width", "height", "size")
    list_filter = ("kind",)
    raw_id_fields = ("owner",)

    def has_add_permission(self, request):
        return False
