from django.contrib import admin

from tournaments.models import Entry, Fixture, Tournament


class EntryInline(admin.TabularInline):
    model = Entry
    raw_id_fields = ("team", "paid_by")
    extra = 0


class FixtureInline(admin.TabularInline):
    model = Fixture
    raw_id_fields = ("team_a", "team_b", "venue")
    extra = 0


@admin.register(Tournament)
class TournamentAdmin(admin.ModelAdmin):
    list_display = ("name_ar", "organizer", "state", "first_day", "max_teams", "fee", "prize", "champion")
    list_filter = ("state",)
    search_fields = ("name_ar", "name_en", "organizer__name")
    raw_id_fields = ("organizer", "venue", "champion")
    inlines = [EntryInline, FixtureInline]
