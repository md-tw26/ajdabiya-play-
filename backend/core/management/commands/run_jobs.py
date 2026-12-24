import time

from django.core.management.base import BaseCommand
from django.db import close_old_connections

from core import jobs


class Command(BaseCommand):
    help = "Does the timed work of a live server: expired holds, reminders, late payments, …"

    def add_arguments(self, parser):
        parser.add_argument("--once", action="store_true", help="Run every job once and stop.")

    def handle(self, once, **options):
        while True:
            close_old_connections()
            done = jobs.run_all()
            if once:
                self.stdout.write(str(done))
                return
            time.sleep(jobs.EVERY)
