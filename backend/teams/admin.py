from django.contrib import admin

from teams.models import Team, TeamMember


class MemberInline(admin.TabularInline):
    model = TeamMember
    raw_id_fields = ("user",)
    extra = 0


@admin.register(Team)
class TeamAdmin(admin.ModelAdmin):
    list_display = ("name_ar", "short_name", "city", "wins", "draws", "losses", "recruiting", "closed_at")
    list_filter = ("city", "recruiting")
    search_fields = ("name_ar", "name_en")
    raw_id_fields = ("crest", "cover")
    inlines = [MemberInline]
