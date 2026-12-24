from django.contrib import admin

from core.models import City, District


class DistrictInline(admin.TabularInline):
    model = District
    extra = 1


@admin.register(City)
class CityAdmin(admin.ModelAdmin):
    list_display = ("name_ar", "name_en", "position", "active")
    list_editable = ("position", "active")
    prepopulated_fields = {"slug": ("name_en",)}
    inlines = [DistrictInline]
