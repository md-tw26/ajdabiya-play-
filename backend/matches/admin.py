from django.contrib import admin

from matches.models import Challenge, Match, MatchPlayer


class PlayerInline(admin.TabularInline):
    model = MatchPlayer
    raw_id_fields = ("user",)
    extra = 0


@admin.register(Match)
class MatchAdmin(admin.ModelAdmin):
    """`disputes` counts how often the sides did not agree on a score."""

    list_display = ("start", "venue", "kind", "team_a", "team_b", "state", "score", "disputes")
    list_filter = ("state", "kind", ("result_confirmed_at", admin.EmptyFieldListFilter))
    search_fields = ("team_a__name_ar", "team_b__name_ar", "created_by__name")
    raw_id_fields = ("venue", "created_by", "team_a", "team_b", "booking", "mvp", "result_by")
    date_hierarchy = "start"
    inlines = [PlayerInline]

    @admin.display(description="النتيجة")
    def score(self, match):
        return "—" if match.score_a is None else f"{match.score_a} - {match.score_b}"


@admin.register(Challenge)
class ChallengeAdmin(admin.ModelAdmin):
    list_display = ("from_team", "to_team", "at", "state", "created_at")
    list_filter = ("state",)
    raw_id_fields = ("from_team", "to_team", "sent_by", "venue", "answers", "match")
