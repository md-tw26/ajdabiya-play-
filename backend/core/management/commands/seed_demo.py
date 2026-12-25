from django.conf import settings
from django.core.management.base import BaseCommand, CommandError

from accounts.models import User
from core.demo.build import PASSWORD, fill


class Command(BaseCommand):
    help = "Fills an empty development database with invented people, pitches and matches."

    def handle(self, **options):
        if not settings.TRYING:
            raise CommandError("Sample data does not belong on a live server.")
        if User.objects.exists():
            raise CommandError("The database is not empty. Sample data is only added to a new one.")
        # Others can reach a trial on the internet, and the sample password is no
        # secret. There `manage.py live` gives the admin account its own.
        fill(admin_password=PASSWORD if settings.DEBUG else None)
        self.stdout.write(self.style.SUCCESS("Sample data added. Sign in with:"))
        for who, name in (
            ("Captain of نسور أجدابيا, organiser of a cup", "demo@ajdabiyaplay.ly"),
            ("Captain of فرسان الخليج (the other side)", "anas.kilani"),
            ("Owner of three pitches", "waha.owner"),
            ("Tournament organiser", "mounir.org"),
            *([("Admin site", "admin")] if settings.DEBUG else []),
        ):
            self.stdout.write(f"  {name:<24} {PASSWORD}   {who}")
