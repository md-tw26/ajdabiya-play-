"""Makes searching inside names fast once there are many of them.

Uses the `pg_trgm` extension that comes with a normal PostgreSQL. Where it is
missing (the small built-in database) search still works, just without the
index."""

from django.db import migrations

TABLES = ["accounts_user", "teams_team", "venues_venue", "tournaments_tournament", "social_post"]

ADD = "DO $$ BEGIN CREATE EXTENSION IF NOT EXISTS pg_trgm;\n" + "\n".join(
    f"CREATE INDEX {t}_search ON {t} USING gin (search_text gin_trgm_ops);" for t in TABLES
) + """
EXCEPTION WHEN undefined_file OR feature_not_supported OR insufficient_privilege THEN
    RAISE NOTICE 'pg_trgm is not available: search works without its index';
END $$;"""
REMOVE = "\n".join(f"DROP INDEX IF EXISTS {t}_search;" for t in TABLES)


class Migration(migrations.Migration):
    dependencies = [
        ("core", "0002_cities"),
        ("accounts", "0001_initial"),
        ("teams", "0001_initial"),
        ("venues", "0001_initial"),
        ("tournaments", "0001_initial"),
        ("social", "0001_initial"),
    ]
    operations = [migrations.RunSQL(ADD, REMOVE)]
