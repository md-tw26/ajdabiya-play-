from django import forms
from django.contrib import admin
from django.db.models import F

from chat import service
from chat.models import Message, Thread, ThreadKind


class SupportInbox(Thread):
    """Conversations between people and the AjdabiyaPlay team."""

    class Meta:
        proxy = True
        verbose_name = "رسالة إلى الفريق"
        verbose_name_plural = "بريد الدعم"


class ReplyForm(forms.ModelForm):
    reply = forms.CharField(
        label="ردّك", required=False, max_length=2000, widget=forms.Textarea(attrs={"rows": 4, "cols": 70})
    )

    class Meta:
        model = SupportInbox
        fields = ()


class NeedsAnswer(admin.SimpleListFilter):
    title = "بانتظار رد"
    parameter_name = "waiting"

    def lookups(self, request, model_admin):
        return [("yes", "نعم")]

    def queryset(self, request, queryset):
        if self.value() == "yes":
            return queryset.exclude(last_message__sender=service.support_user())
        return queryset


@admin.register(SupportInbox)
class SupportInboxAdmin(admin.ModelAdmin):
    """Private conversations between users are not shown anywhere here, only the
    ones people write to the team."""

    form = ReplyForm
    list_display = ("person", "last_words", "when")
    list_filter = (NeedsAnswer,)
    fields = ("history", "reply")
    readonly_fields = ("history",)

    def get_queryset(self, request):
        rows = super().get_queryset(request).filter(kind=ThreadKind.SYSTEM)
        return rows.select_related("last_message").order_by(F("last_message__id").desc(nulls_last=True))

    def has_add_permission(self, request):
        return False

    def has_delete_permission(self, request, obj=None):
        return False

    @admin.display(description="من")
    def person(self, thread):
        row = thread.people.exclude(user=service.support_user()).select_related("user").first()
        return row.user if row else "—"

    @admin.display(description="آخر رسالة")
    def last_words(self, thread):
        return thread.last_message and thread.last_message.text[:80]

    @admin.display(description="متى")
    def when(self, thread):
        return thread.last_message and thread.last_message.created_at

    @admin.display(description="المحادثة")
    def history(self, thread):
        from django.utils.html import format_html_join

        rows = Message.objects.filter(thread=thread).select_related("sender").order_by("-id")[:40]
        lines = [(m.sender.name if m.sender else "", m.text) for m in reversed(rows)]
        return format_html_join("", "<p><b>{}</b>: {}</p>", lines)

    def save_model(self, request, obj, form, change):
        if text := form.cleaned_data.get("reply", "").strip():
            service.send(obj, service.support_user(), text=text)
