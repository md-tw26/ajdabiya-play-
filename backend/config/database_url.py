"""Reads the database's address the way people paste it."""

import re
from urllib.parse import quote, unquote

from django.core.exceptions import ImproperlyConfigured

_PARTS = re.compile(
    r"(?P<kind>postgres(?:ql)?)://(?P<user>[^:@/]+)(?::(?P<password>.*))?@(?P<rest>[^@]+)", re.S
)
# What stands in the password's place in the line that Supabase shows.
_PLACE = re.compile(
    r"\[(?:your[-_ ])?(?:(?:database|db)[-_ ])?password\]|your[-_ ](?:(?:database|db)[-_ ])?password", re.I
)
_PROJECT = re.compile(r"postgres\.([a-z0-9]{8,40}):|@db\.([a-z0-9]{8,40})\.supabase\.co")


def tidy(url: str, password: str = "") -> str:
    """Without the blanks and quotes around it, and with the signs in the
    password written so that they cannot be mistaken for parts of an address.

    With `password` the line can be pasted just as Supabase shows it, with
    [YOUR-PASSWORD] still in it."""
    url = url.strip().strip("\"'").strip()
    found = _PARTS.fullmatch(url)
    if not found:
        return url
    typed = password.strip() or unquote(found["password"] or "")
    if _PLACE.fullmatch(typed):
        raise ImproperlyConfigured(
            "DATABASE_URL still has [YOUR-PASSWORD] in it. Type the password of your database in "
            "DATABASE_PASSWORD, or put it there without the brackets."
        )
    if not password.strip() and typed.startswith("[") and typed.endswith("]"):
        typed = typed[1:-1]  # Only the words were replaced; the brackets stayed.
    if not typed:
        return url
    return f"{found['kind']}://{found['user']}:{quote(typed, safe='')}@{found['rest']}"


def supabase_project(url: str) -> str:
    """The web address of the Supabase project this database belongs to, or ""."""
    found = _PROJECT.search(url)
    return f"https://{found[1] or found[2]}.supabase.co" if found and "supabase.co" in url else ""


def other_poolers(host: str) -> list[str]:
    """Supabase has a few poolers in every region (aws-0-eu-west-1, aws-1-…). A
    project lives behind one of them, and the others do not know it."""
    found = re.fullmatch(r"aws-(\d)-(.+\.pooler\.supabase\.com)", host)
    return [f"aws-{n}-{found[2]}" for n in "0123" if n != found[1]] if found else []


def hint(host: str, problem: str = "") -> str:
    """What to try when the database at `host` answers with `problem`, or not at all."""
    supabase = host.endswith((".supabase.co", ".supabase.com"))
    problem = problem.lower()
    if re.fullmatch(r"db\.[a-z0-9]+\.supabase\.co", host):
        return (
            "This is Supabase's direct address, which many hosts cannot reach. In Supabase press "
            'Connect, choose "Session pooler", and use that line in DATABASE_URL.'
        )
    if supabase and "tenant" in problem:
        return (
            "Supabase does not know this address. The password is not the reason: copy the whole "
            'line again from Connect -> "Session pooler" into DATABASE_URL.'
        )
    if supabase and "circuit breaker" in problem:
        return "Supabase had too many wrong passwords and waits two minutes. Correct it, then start again."
    if "password" in problem:
        return "The password is not right." + (
            " Supabase gives a new one under Database -> Settings -> Reset database password."
            " Write it in DATABASE_PASSWORD."
            if supabase
            else ""
        )
    if supabase:
        return "Is the project paused? Open it in Supabase's dashboard to wake it."
    return "Check DATABASE_URL."
