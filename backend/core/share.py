"""The small public pages behind shared links: /p/ a post, /m/ a match, /v/ a
pitch, /t/ a tournament, /u/ a person.

Whoever gets the link on WhatsApp sees a title, a line and a picture there,
then a page with a button that opens the same thing in the app. A page tells
only what the app itself shows to someone without an account.
"""

from dataclasses import dataclass, field

from django.shortcuts import render
from django.views.decorators.http import require_safe

from accounts.models import User
from core.bundle import file_url
from core.errors import ApiError
from core.text import spoken_time
from matches.models import Match, MatchState
from social import service as social
from tournaments.models import Tournament, TournamentState
from venues.models import Venue, VenueState


@dataclass
class Card:
    title: str
    text: str = ""
    facts: list[str] = field(default_factory=list)
    picture: str = ""


def _page(request, place: str, card: Card | None):
    """`place` is where the app opens: "p/<id>"."""
    answer = render(
        request,
        "share.html",
        {"card": card, "app": f"ajdabiyaplay://open/{place}", "address": request.build_absolute_uri()},
        status=200 if card else 404,
    )
    # Nothing on this page comes from elsewhere, and it runs no script.
    answer["Content-Security-Policy"] = "default-src 'none'; img-src 'self' https:; style-src 'unsafe-inline'"
    answer["Cache-Control"] = "public, max-age=300"
    return answer


@require_safe
def post(request, post_id):
    try:
        found = social.find(post_id, None)
    except ApiError:
        return _page(request, f"p/{post_id}", None)
    media = found.media
    picture = file_url(media.thumb or media.file, request) if media and media.kind == "image" else ""
    return _page(
        request,
        f"p/{post_id}",
        Card(found.author.name, found.text[:300], [f"@{found.author.username}"], picture),
    )


@require_safe
def person(request, username):
    user = User.objects.filter(username__iexact=username, is_active=True).select_related("city").first()
    if user is None:
        return _page(request, f"u/{username}", None)
    facts = [f"@{user.username}", *([user.city.name_ar] if user.city else [])]
    picture = file_url(user.avatar.thumb or user.avatar.file, request) if user.avatar else ""
    return _page(request, f"u/{user.username}", Card(user.name, user.bio, facts, picture))


@require_safe
def match(request, match_id):
    rows = Match.objects.select_related("venue", "team_a", "team_b").exclude(state=MatchState.CANCELLED)
    found = rows.filter(id=match_id).first()
    if found is None:
        return _page(request, f"m/{match_id}", None)
    if found.team_a and found.team_b:
        title = f"{found.team_a.name_ar} × {found.team_b.name_ar}"
    else:
        title = f"مباراة في {found.venue.name_ar}" if found.venue else "مباراة"
    free = found.players_needed - found.players.count()
    facts = [spoken_time(found.start)[0], *([found.venue.name_ar] if found.venue else [])]
    if found.state == MatchState.FINISHED and found.score_a is not None:
        facts.append(f"النتيجة {found.score_a} - {found.score_b}")
    elif free > 0:
        facts.append(f"بقي {free} مقاعد" if 3 <= free <= 10 else f"المقاعد الشاغرة: {free}")
    return _page(request, f"m/{match_id}", Card(title, found.note, facts))


@require_safe
def venue(request, venue_id):
    rows = Venue.objects.select_related("city", "district").filter(state=VenueState.ACTIVE)
    found = rows.filter(id=venue_id).first()
    if found is None:
        return _page(request, f"v/{venue_id}", None)
    place = "، ".join(p.name_ar for p in (found.district, found.city) if p)
    first = found.photos.select_related("upload").first()
    picture = file_url(first.upload.thumb or first.upload.file, request) if first else ""
    facts = [place, f"{found.price_per_hour} د.ل للساعة", found.get_kind_display()]
    return _page(request, f"v/{venue_id}", Card(found.name_ar, found.about_ar, facts, picture))


@require_safe
def tournament(request, tournament_id):
    rows = Tournament.objects.exclude(state=TournamentState.CANCELLED).select_related("venue")
    found = rows.filter(id=tournament_id).first()
    if found is None:
        return _page(request, f"t/{tournament_id}", None)
    facts = [f"من {found.first_day:%Y/%m/%d} إلى {found.last_day:%Y/%m/%d}"]
    facts += [f"الجائزة {found.prize} د.ل"] if found.prize else []
    facts += [f"رسوم الفريق {found.fee} د.ل" if found.fee else "المشاركة مجانية"]
    return _page(request, f"t/{tournament_id}", Card(found.name_ar, found.about_ar, facts))
