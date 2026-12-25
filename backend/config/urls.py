"""Every address of the server.

/api/v1/…   what the app talks to (each line below is one address)
/api/docs/  an interactive page to read and try them
/admin/     the team's site
/p/…  /m/…  /v/…  /t/…  /u/…   the pages behind shared links
"""

from django.conf import settings
from django.contrib import admin
from django.shortcuts import redirect
from django.urls import include, path, re_path
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView

from accounts import views as accounts
from bookings import views as bookings
from chat import views as chat
from core import share
from core import views as core
from matches import views as matches
from notifications import views as notifications
from search import views as search
from social import views as social
from support import views as support
from teams import views as teams
from tournaments import views as tournaments
from uploads import views as uploads
from uploads.serve import media
from venues import views as venues
from wallet import views as wallet

api = [
    path("setup/", core.setup),
    path("health/", core.health),
    # ---- signing up and in
    path("auth/sign-in/", accounts.sign_in),
    path("auth/refresh/", accounts.refresh),
    path("auth/sign-out/", accounts.sign_out),
    path("auth/sign-up/", accounts.sign_up),
    path("auth/sign-up/verify/", accounts.sign_up_verify),
    path("auth/code/resend/", accounts.resend_code),
    path("auth/username/", accounts.username_available),
    path("auth/password/reset/", accounts.reset_start),
    path("auth/password/reset/check/", accounts.reset_check),
    path("auth/password/reset/finish/", accounts.reset_finish),
    path("auth/password/change/", accounts.change_password),
    path("auth/sessions/", accounts.sessions),
    path("auth/sessions/<uuid:session_id>/", accounts.one_session),
    path("auth/push-token/", accounts.push_token),
    # ---- my account and other people
    path("me/", accounts.me),
    path("me/close/", accounts.close_account),
    path("me/people/", accounts.my_people),
    path("people/suggested/", accounts.suggested),
    path("people/@<str:username>/", accounts.person_by_username),
    path("people/<uuid:user_id>/", accounts.person),
    path("people/<uuid:user_id>/followers/", accounts.followers),
    path("people/<uuid:user_id>/following/", accounts.following),
    path("people/<uuid:user_id>/follow/", accounts.follow),
    path("people/<uuid:user_id>/block/", accounts.block),
    path("people/<uuid:user_id>/posts/", social.posts_by),
    path("people/<uuid:user_id>/matches/", matches.of_person),
    path("follow-requests/<int:link_id>/", accounts.answer_follow),
    # ---- posts, comments, stories
    path("posts/", social.posts),
    path("posts/popular/", social.popular),
    path("posts/saved/", social.saved),
    path("posts/<uuid:post_id>/", social.post),
    path("posts/<uuid:post_id>/share/", social.share),
    path("posts/<uuid:post_id>/vote/", social.vote),
    path("posts/<uuid:post_id>/join/", social.join),
    path("posts/<uuid:post_id>/comments/", social.comments),
    re_path(r"^posts/(?P<post_id>[0-9a-f-]{36})/(?P<what>like|save|hide)/$", social.mark),
    path("recruit-requests/<uuid:request_id>/", social.answer_join),
    path("comments/<uuid:comment_id>/", social.comment),
    path("comments/<uuid:comment_id>/like/", social.like_comment),
    path("tags/", social.trending),
    path("tags/<str:tag>/", social.tagged),
    path("stories/", social.story_list),
    path("stories/<uuid:story_id>/", social.story),
    path("stories/of/<uuid:user_id>/seen/", social.story_seen),
    path("uploads/", uploads.upload),
    path("search/", search.search),
    # ---- pitches and booking
    path("venues/", venues.venues),
    path("venues/<uuid:venue_id>/", venues.venue),
    path("venues/<uuid:venue_id>/favorite/", venues.favorite),
    path("venues/<uuid:venue_id>/reviews/", venues.reviews),
    path("availability/", bookings.availability),
    path("bookings/", bookings.mine),
    path("bookings/hold/", bookings.hold),
    path("bookings/<uuid:booking_id>/", bookings.one),
    path("bookings/<uuid:booking_id>/confirm/", bookings.confirm),
    path("bookings/<uuid:booking_id>/cancel/", bookings.cancel),
    # ---- running a pitch
    path("manage/venues/", venues.my_venues),
    path("manage/venues/<uuid:venue_id>/", venues.change_venue),
    path("manage/venues/<uuid:venue_id>/summary/", venues.summary),
    path("manage/venues/<uuid:venue_id>/days/<str:day>/", venues.day),
    path("manage/venues/<uuid:venue_id>/close/", venues.close_time),
    path("manage/venues/<uuid:venue_id>/staff/", venues.staff),
    path("manage/venues/<uuid:venue_id>/staff/<uuid:user_id>/", venues.one_staff),
    re_path(
        r"^manage/bookings/(?P<booking_id>[0-9a-f-]{36})/(?P<action>paid|no_show|cancel|open)/$",
        venues.booking_action,
    ),
    # ---- money
    path("wallet/", wallet.wallet),
    path("payments/", wallet.start),
    path("payments/webhook/", wallet.webhook),
    path("payments/<uuid:payment_id>/", wallet.one),
    path("payments/<uuid:payment_id>/test-card/", wallet.pay_with_test_card),
    # ---- teams
    path("teams/", teams.teams),
    path("teams/requests/", teams.my_requests),
    path("teams/requests/<uuid:request_id>/", teams.answer),
    path("teams/<uuid:team_id>/", teams.team),
    path("teams/<uuid:team_id>/ask/", teams.ask),
    path("teams/<uuid:team_id>/invite/", teams.invite),
    path("teams/<uuid:team_id>/leave/", teams.leave),
    path("teams/<uuid:team_id>/players/<uuid:user_id>/", teams.member),
    path("teams/<uuid:team_id>/matches/", matches.of_team),
    # ---- matches and challenges
    path("matches/", matches.matches),
    path("matches/<uuid:match_id>/", matches.match),
    path("matches/<uuid:match_id>/place/", matches.place),
    path("matches/<uuid:match_id>/cancel/", matches.cancel),
    path("matches/<uuid:match_id>/result/", matches.result),
    path("matches/<uuid:match_id>/result/answer/", matches.answer_result),
    path("matches/<uuid:match_id>/ratings/", matches.ratings),
    path("challenges/", matches.challenge_list),
    path("challenges/<uuid:challenge_id>/", matches.challenge),
    path("challenges/<uuid:challenge_id>/answer/", matches.answer_challenge),
    path("challenges/<uuid:challenge_id>/counter/", matches.counter_challenge),
    # ---- tournaments
    path("tournaments/", tournaments.tournaments),
    path("tournaments/<uuid:tournament_id>/", tournaments.tournament),
    path("tournaments/<uuid:tournament_id>/entry/", tournaments.entry),
    path("tournaments/<uuid:tournament_id>/start/", tournaments.start),
    path("tournaments/<uuid:tournament_id>/fixtures/<uuid:fixture_id>/", tournaments.score),
    # ---- conversations, notifications, support
    path("threads/", chat.threads),
    path("threads/direct/", chat.open_direct),
    path("threads/support/", chat.open_support),
    path("threads/<uuid:thread_id>/", chat.thread),
    path("threads/<uuid:thread_id>/messages/", chat.messages),
    path("threads/<uuid:thread_id>/read/", chat.read_thread),
    path("messages/<uuid:message_id>/", chat.message),
    path("messages/<uuid:message_id>/reactions/", chat.react),
    path("notifications/", notifications.notifications),
    path("notifications/read/", notifications.mark_read),
    path("notifications/<uuid:notice_id>/", notifications.one),
    path("tickets/", support.tickets),
]

urlpatterns = [
    path("", lambda request: redirect(settings.WEB_APP_URL or "/admin/")),
    path("api/v1/", include(api)),
    path("api/schema/", SpectacularAPIView.as_view(), name="schema"),
    path("api/docs/", SpectacularSwaggerView.as_view(url_name="schema")),
    path("admin/", admin.site.urls),
    path("p/<uuid:post_id>", share.post),
    path("m/<uuid:match_id>", share.match),
    path("v/<uuid:venue_id>", share.venue),
    path("t/<uuid:tournament_id>", share.tournament),
    path("u/<str:username>", share.person),
]

if settings.STORAGES["default"]["BACKEND"].endswith("FileSystemStorage"):
    urlpatterns.append(path("media/<path:path>", media))

admin.site.site_header = "إدارة أجدابيا بلاي"
admin.site.site_title = "أجدابيا بلاي"
admin.site.index_title = "لوحة الإدارة"
