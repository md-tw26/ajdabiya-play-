"""Reads the database's address the way people paste it."""

import re
from urllib.parse import quote, unquote

_PARTS = re.compile(r"(?P<kind>postgres(?:ql)?)://(?P<user>[^:@/]+):(?P<password>.*)@(?P<rest>[^@]+)", re.S)
_PROJECT = re.compile(r"postgres\.([a-z0-9]{8,40}):|@db\.([a-z0-9]{8,40})\.supabase\.co")


def tidy(url: str) -> str:
    """Without the blanks and quotes around it, and with the signs in the
    password written so that they cannot be mistaken for parts of an address."""
    url = url.strip().strip("\"'").strip()
    found = _PARTS.fullmatch(url)
    if not found:
        return url
    password = found["password"]
    if "YOUR-PASSWORD" in password.upper():
        raise ValueError(
            "DATABASE_URL still says [YOUR-PASSWORD]. Put the password of your database there, "
            "without the brackets."
        )
    return f"{found['kind']}://{found['user']}:{quote(unquote(password), safe='')}@{found['rest']}"


def supabase_project(url: str) -> str:
    """The web address of the Supabase project this database belongs to, or ""."""
    found = _PROJECT.search(url)
    return f"https://{found[1] or found[2]}.supabase.co" if found and "supabase.co" in url else ""


def hint(host: str) -> str:
    """What to try when the database does not answer."""
    if re.fullmatch(r"db\.[a-z0-9]+\.supabase\.co", host):
        return (
            "This is Supabase's direct address, which many hosts cannot reach. In Supabase press "
            'Connect, choose "Session pooler", and use that address in DATABASE_URL.'
        )
    if host.endswith(".pooler.supabase.com"):
        return "Check the password in DATABASE_URL, and that the Supabase project is not paused."
    return "Check DATABASE_URL."
