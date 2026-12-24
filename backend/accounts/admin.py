from django.contrib import admin, messages
from django.contrib.auth.admin import UserAdmin
from django.contrib.auth.forms import AdminUserCreationForm
from django.contrib.auth.models import Group

from accounts import tokens
from accounts.models import AuthSession, PlayerStats, User

admin.site.unregister(Group)


class NewUserForm(AdminUserCreationForm):
    class Meta:
        model = User
        fields = ("phone", "name", "role")


class StatsInline(admin.StackedInline):
    model = PlayerStats
    can_delete = False
    readonly_fields = (
        "matches",
        "goals",
        "assists",
        "mvp",
        "wins",
        "draws",
        "losses",
        "clean_sheets",
        "rating",
    )
    fields = (*readonly_fields, "earlier")


@admin.register(User)
class PeopleAdmin(UserAdmin):
    """Accounts. Suspending one signs all its devices out at once."""

    add_form = NewUserForm
    list_display = ("name", "username", "phone", "role", "verified", "is_active", "created_at")
    list_filter = ("role", "verified", "is_active", "city", "looking_for_team")
    search_fields = ("name", "name_en", "username", "phone", "email")
    ordering = ("-id",)
    readonly_fields = ("created_at", "last_seen_at", "last_login", "deleted_at")
    autocomplete_fields = ()
    raw_id_fields = ("avatar",)
    filter_horizontal = ("user_permissions",)
    inlines = [StatsInline]
    actions = ("verify", "suspend", "restore")
    fieldsets = (
        ("الحساب", {"fields": ("phone", "email", "username", "password", "role", "verified", "is_active")}),
        ("الملف", {"fields": ("name", "name_en", "bio", "city", "district", "avatar")}),
        ("كرة القدم", {"fields": ("position", "foot", "level", "number", "looking_for_team")}),
        (
            "لوحة الإدارة",
            {"fields": ("is_staff", "is_superuser", "user_permissions"), "classes": ("collapse",)},
        ),
        ("تواريخ", {"fields": ("created_at", "last_seen_at", "last_login", "deleted_at")}),
    )
    add_fieldsets = (
        (None, {"fields": ("phone", "name", "role", "usable_password", "password1", "password2")}),
    )

    @admin.action(description="توثيق الحسابات المحددة")
    def verify(self, request, queryset):
        messages.success(request, f"وُثّق {queryset.update(verified=True)} حساباً.")

    @admin.action(description="إيقاف الحسابات المحددة")
    def suspend(self, request, queryset):
        people = queryset.exclude(pk=request.user.pk)
        count = people.update(is_active=False)
        tokens.end_sessions(AuthSession.objects.filter(user__in=queryset.exclude(pk=request.user.pk)))
        messages.warning(request, f"أُوقف {count} حساباً وأُنهيت جلساتها.")

    @admin.action(description="إعادة تفعيل الحسابات المحددة")
    def restore(self, request, queryset):
        messages.success(request, f"فُعّل {queryset.filter(deleted_at=None).update(is_active=True)} حساباً.")


@admin.register(AuthSession)
class SessionAdmin(admin.ModelAdmin):
    list_display = ("user", "device", "platform", "ip", "last_active_at", "revoked_at")
    list_filter = ("platform",)
    search_fields = ("user__name", "user__username", "user__phone", "ip")
    readonly_fields = [f.name for f in AuthSession._meta.fields if f.name != "id"]
    exclude = ("access_hash", "refresh_hash", "previous_refresh_hash", "push_token")
    actions = ("end",)

    def has_add_permission(self, request):
        return False

    @admin.action(description="إنهاء الجلسات المحددة")
    def end(self, request, queryset):
        tokens.end_sessions(queryset)
