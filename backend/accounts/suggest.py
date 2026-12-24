from django.db.models import Case, Count, IntegerField, Q, Value, When

from accounts.models import Follow, FollowState, Role, User
from accounts.social_graph import hidden_from


def suggest_players(viewer: User | None, limit: int = 20) -> list:
    """People the viewer does not follow yet: the same city first, then the
    ones most followed."""
    people = User.objects.filter(is_active=True, profile_done=True).exclude(role=Role.ADMIN)
    near = Value(0)
    if viewer:
        known = Follow.objects.filter(follower=viewer).values("followed_id")
        people = people.exclude(id=viewer.id).exclude(id__in=known).exclude(id__in=hidden_from(viewer))
        near = Case(When(city_id=viewer.city_id, then=1), default=0, output_field=IntegerField())
    fans = Count("follower_links", filter=Q(follower_links__state=FollowState.ACCEPTED))
    ranked = people.annotate(near=near, fans=fans).order_by("-near", "-fans", "-id")
    return list(ranked.values_list("id", flat=True)[:limit])
