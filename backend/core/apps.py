from django.apps import AppConfig
from django.db.models.signals import post_migrate


class CoreConfig(AppConfig):
    name = "core"
    verbose_name = "الأساس"

    def ready(self):
        from core import checks  # noqa: F401  (registers the start-up checks)
        from core.supabase import close_the_side_door

        def last_step(using, **kwargs):
            close_the_side_door(using)

        # Sent after every `migrate`, so new tables are never left open.
        post_migrate.connect(last_step, sender=self, weak=False, dispatch_uid="supabase")
