from django import forms
from django.contrib import admin

from accounts.models import User
from notifications.models import NoticeKind, Notification
from notifications.service import notify


class NewsForm(forms.ModelForm):
    """Writes to everyone at once."""

    class Meta:
        model = Notification
        fields = ("text_ar", "text_en")


@admin.register(Notification)
class NotificationAdmin(admin.ModelAdmin):
    """ "Add" sends a line of news to every active account."""

    list_display = ("created_at", "user", "kind", "text_ar", "read_at")
    list_filter = ("kind",)
    search_fields = ("user__name", "text_ar")
    form = NewsForm

    def has_change_permission(self, request, obj=None):
        return False

    def save_model(self, request, obj, form, change):
        people = User.objects.filter(is_active=True, profile_done=True)
        ids = list(people.values_list("id", flat=True))
        for user_id in ids:
            sent = notify(user_id, NoticeKind.SYSTEM, obj.text_ar, obj.text_en or obj.text_ar)
            obj.pk = sent.pk
        self.message_user(request, f"أُرسل الخبر إلى {len(ids)} حساباً.")

    def log_addition(self, request, obj, message):
        return None
