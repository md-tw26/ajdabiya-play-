#!/usr/bin/env python
"""Django's command-line tool: `python manage.py <command>`."""

import os
import sys


def main():
    os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings")
    from django.core.exceptions import ImproperlyConfigured
    from django.core.management import execute_from_command_line

    try:
        execute_from_command_line(sys.argv)
    except ImproperlyConfigured as problem:
        if "--traceback" in sys.argv:
            raise
        # Whoever set the server up needs this line, not a page of code.
        sys.exit(f"The settings are not complete. {problem}")


if __name__ == "__main__":
    main()
