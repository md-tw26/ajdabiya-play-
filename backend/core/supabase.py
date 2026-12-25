"""Closes the side door that a Supabase project has.

Supabase puts a web address (its "Data API") in front of the database. Our app
never uses it: everything goes through this server, which knows the rules. So
the visitors of that address get no rights to our tables, not even the holder
of the project's secret key (service_role), and row security is switched on
with no exceptions, which shuts the others out a second time. The tables belong
to this server's own user, whom row security does not hold back.

On any other PostgreSQL those visitors do not exist and nothing happens.
"""

from django.db import connections

VISITORS = ("anon", "authenticated", "service_role")


def close_the_side_door(using: str = "default", **kwargs) -> int:
    """Returns how many tables were still open."""
    with connections[using].cursor() as cursor:
        cursor.execute("SELECT rolname FROM pg_roles WHERE rolname = ANY(%s)", [list(VISITORS)])
        present = [name for (name,) in cursor.fetchall()]
        if not present:
            return 0
        who = ", ".join(present)
        for things in ("TABLES", "SEQUENCES", "FUNCTIONS"):
            # Tables that later migrations add, and the ones that are there.
            cursor.execute(f"ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON {things} FROM {who}")
        cursor.execute(f"REVOKE ALL ON ALL TABLES IN SCHEMA public FROM {who}")
        cursor.execute(f"REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM {who}")
        cursor.execute(
            """
            SELECT 'public.' || quote_ident(c.relname)
            FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p') AND NOT c.relrowsecurity
              AND pg_get_userbyid(c.relowner) = current_user
            """
        )
        still_open = [name for (name,) in cursor.fetchall()]
        for table in still_open:
            cursor.execute(f"ALTER TABLE {table} ENABLE ROW LEVEL SECURITY")
        return len(still_open)
