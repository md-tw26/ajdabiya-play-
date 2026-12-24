from django.contrib import admin
from django.utils import timezone

from social.models import Comment, Post, Story


@admin.register(Post)
class PostAdmin(admin.ModelAdmin):
    """Removing a post hides it from the app and keeps it here as evidence."""

    list_display = ("__str__", "author", "kind", "created_at", "removed_at")
    list_filter = ("kind", ("removed_at", admin.EmptyFieldListFilter))
    search_fields = ("text", "author__name", "author__username")
    raw_id_fields = ("author", "media")
    readonly_fields = ("created_at", "edited_at")
    actions = ("remove", "bring_back")

    @admin.action(description="إزالة المنشورات المحددة من التطبيق")
    def remove(self, request, queryset):
        queryset.update(removed_at=timezone.now())

    @admin.action(description="إعادة المنشورات المحددة")
    def bring_back(self, request, queryset):
        queryset.update(removed_at=None)


@admin.register(Comment)
class CommentAdmin(admin.ModelAdmin):
    list_display = ("__str__", "author", "post", "created_at")
    search_fields = ("text", "author__name", "author__username")
    raw_id_fields = ("author", "post", "parent")


@admin.register(Story)
class StoryAdmin(admin.ModelAdmin):
    list_display = ("author", "kind", "caption", "created_at")
    raw_id_fields = ("author", "media")
