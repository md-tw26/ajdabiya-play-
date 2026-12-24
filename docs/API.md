<div dir="rtl">

# عناوين الخادم (API)

كل العناوين تبدأ بـ ‎`/api/v1`. الصفحة نفسها تفاعلية على الخادم: ‎`/api/docs/`‎.

- **الدخول:** أرسل المفتاح مع كل طلب: `Authorization: Bearer <access>`‎. العناوين المعلّمة بـ «نعم» تعمل للزائر أيضاً.
- **الأخطاء** كلها بشكل واحد: ‎`{"error": {"code": "slot_taken", "message": "…"}}`‎. التطبيق يختار جملته من `code`.
- **الأوقات** بصيغة ISO 8601، و**المبالغ** دنانير صحيحة.
- **الاتصال اللحظي:** `ws(s)://<server>/ws/`‎، وأول رسالة ‎`{"type": "hello", "access": "<access>"}`‎.
- هذا الملف مولّد من الكود: `python manage.py api_list` (141 عنواناً).

</div>

## الإعداد والصحة

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/health/` | Says "ok" when the server and its database answer | نعم |
| GET | `/setup/` | What the app needs before anyone signs in: cities and the rules it shows | نعم |

## التسجيل والدخول

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| POST | `/auth/code/resend/` | Sends a new code, after half a minute at the earliest | نعم |
| POST | `/auth/password/change/` | Changes the password and signs the other devices out |  |
| POST | `/auth/password/reset/` | Sends a code to the account's phone, if there is such an account | نعم |
| POST | `/auth/password/reset/check/` | Says whether the code is right without using it up | نعم |
| POST | `/auth/password/reset/finish/` | Sets the new password and signs every device out | نعم |
| PUT | `/auth/push-token/` | Remembers where this phone receives push alerts |  |
| POST | `/auth/refresh/` | Trades the refresh key for a new pair of keys | نعم |
| GET | `/auth/sessions/` | The devices I am signed in on. DELETE ends all but this one |  |
| DELETE | `/auth/sessions/` | The devices I am signed in on. DELETE ends all but this one |  |
| DELETE | `/auth/sessions/{session_id}/` | Ends the session of one of my devices |  |
| POST | `/auth/sign-in/` | Signs in with a phone number, an email or a username | نعم |
| POST | `/auth/sign-out/` | Ends the session of this device |  |
| POST | `/auth/sign-up/` | Checks the form and sends a code to the phone. No account exists yet | نعم |
| POST | `/auth/sign-up/verify/` | Checks the code, creates the account and signs it in | نعم |
| GET | `/auth/username/` | Whether `?username=` is free | نعم |

## حسابي والناس

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| POST | `/follow-requests/{link_id}/` | Accepts or declines someone who asked to follow me |  |
| GET | `/me/` | My account: profile, privacy and alert settings |  |
| PATCH | `/me/` | My account: profile, privacy and alert settings |  |
| POST | `/me/close/` | Deletes my account and personal data. Needs the password |  |
| GET | `/me/people/` | The ids of everyone I follow, asked to follow, or blocked |  |
| GET | `/people/{user_id}/` | Someone's profile | نعم |
| PUT | `/people/{user_id}/block/` | Blocks (PUT) or unblocks (DELETE) someone |  |
| DELETE | `/people/{user_id}/block/` | Blocks (PUT) or unblocks (DELETE) someone |  |
| PUT | `/people/{user_id}/follow/` | Follows (PUT) or unfollows (DELETE) someone |  |
| DELETE | `/people/{user_id}/follow/` | Follows (PUT) or unfollows (DELETE) someone |  |
| GET | `/people/{user_id}/followers/` | Who follows this person | نعم |
| GET | `/people/{user_id}/following/` | Who this person follows | نعم |
| GET | `/people/{user_id}/matches/` | The matches a person played, newest first. Hidden with their statistics | نعم |
| GET | `/people/{user_id}/posts/` | One person's posts, newest first | نعم |
| GET | `/people/@{username}/` | A profile by its @username, for mentions and shared links | نعم |
| GET | `/people/suggested/` | Players worth following: same city first, then the most followed | نعم |

## المنشورات والقصص

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| DELETE | `/comments/{comment_id}/` | Deletes a comment of mine, or any comment under my own post |  |
| PUT | `/comments/{comment_id}/like/` | Likes a comment, or takes the like back |  |
| DELETE | `/comments/{comment_id}/like/` | Likes a comment, or takes the like back |  |
| GET | `/posts/` | The home feed, newest first, or a new post | نعم |
| POST | `/posts/` | The home feed, newest first, or a new post |  |
| GET | `/posts/{post_id}/` | One post. Its author can change its text or delete it | نعم |
| PATCH | `/posts/{post_id}/` | One post. Its author can change its text or delete it |  |
| DELETE | `/posts/{post_id}/` | One post. Its author can change its text or delete it |  |
| PUT | `/posts/{post_id}/{what}/` | Likes, saves or hides a post (PUT), or takes it back (DELETE) |  |
| DELETE | `/posts/{post_id}/{what}/` | Likes, saves or hides a post (PUT), or takes it back (DELETE) |  |
| GET | `/posts/{post_id}/comments/` | The comments of a post, or a new one | نعم |
| POST | `/posts/{post_id}/comments/` | The comments of a post, or a new one |  |
| PUT | `/posts/{post_id}/join/` | Asks to fill a "player wanted" place, or takes the request back |  |
| DELETE | `/posts/{post_id}/join/` | Asks to fill a "player wanted" place, or takes the request back |  |
| POST | `/posts/{post_id}/share/` | Counts one more share |  |
| POST | `/posts/{post_id}/vote/` | Votes in a poll, once |  |
| GET | `/posts/popular/` | The nine photos and clips people liked most in the last 30 days | نعم |
| GET | `/posts/saved/` | The posts I saved |  |
| POST | `/recruit-requests/{request_id}/` | Accepts or declines a player who answered my "player wanted" post |  |
| GET | `/stories/` | The stories of the last 24 hours, grouped by person, or a new one | نعم |
| POST | `/stories/` | The stories of the last 24 hours, grouped by person, or a new one |  |
| DELETE | `/stories/{story_id}/` | Deletes a story of mine |  |
| PUT | `/stories/of/{user_id}/seen/` | Marks someone's stories as seen |  |
| GET | `/tags/` | The hashtags used most in the last 30 days | نعم |
| GET | `/tags/{tag}/` | Posts that use a hashtag | نعم |
| POST | `/uploads/` | Sends a picture or a clip |  |

## البحث

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/search/` | Finds people, teams, pitches, posts, tournaments and hashtags | نعم |

## الملاعب والحجز

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/availability/` | What is taken, for one pitch or for all of them | نعم |
| GET | `/bookings/` | My bookings: coming and past, newest first. Holds are not listed |  |
| GET | `/bookings/{booking_id}/` | One booking of mine |  |
| POST | `/bookings/{booking_id}/cancel/` | Cancels a booking of mine |  |
| POST | `/bookings/{booking_id}/confirm/` | Turns my hold into a booking, paid from the wallet or in cash there |  |
| POST | `/bookings/hold/` | Keeps an hour for five minutes while I pay (POST), or lets it go (DELETE) |  |
| DELETE | `/bookings/hold/` | Keeps an hour for five minutes while I pay (POST), or lets it go (DELETE) |  |
| GET | `/venues/` | Every pitch that takes bookings, optionally of one `city` | نعم |
| GET | `/venues/{venue_id}/` | One pitch | نعم |
| PUT | `/venues/{venue_id}/favorite/` | Marks a pitch as a favourite, or takes the mark off |  |
| DELETE | `/venues/{venue_id}/favorite/` | Marks a pitch as a favourite, or takes the mark off |  |
| GET | `/venues/{venue_id}/reviews/` | The reviews of a pitch, or mine after I played there | نعم |
| POST | `/venues/{venue_id}/reviews/` | The reviews of a pitch, or mine after I played there |  |

## إدارة الملعب (صاحبه وموظفوه)

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| POST | `/manage/bookings/{booking_id}/{action}/` | Cash received (`paid`), nobody came (`no_show`), `cancel` with a full |  |
| GET | `/manage/venues/` | The pitches I own or work at, or a new one (it waits for approval) |  |
| POST | `/manage/venues/` | The pitches I own or work at, or a new one (it waits for approval) |  |
| PATCH | `/manage/venues/{venue_id}/` | Changes a pitch of mine: price, hours, photos, or pausing it |  |
| POST | `/manage/venues/{venue_id}/close/` | Writes in an hour from the pitch's side: a phone booking or a closure |  |
| GET | `/manage/venues/{venue_id}/days/{day}/` | One day of a pitch I run: every booking, closed hour and who comes |  |
| POST | `/manage/venues/{venue_id}/staff/` | Adds someone to the pitch's staff by username |  |
| DELETE | `/manage/venues/{venue_id}/staff/{user_id}/` | Takes someone off the pitch's staff |  |
| GET | `/manage/venues/{venue_id}/summary/` | The last 30 days of a pitch I run, and what is coming |  |

## المحفظة والدفع

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| POST | `/payments/` | Opens a card payment for a held booking or to fill the wallet |  |
| GET | `/payments/{payment_id}/` | How a payment is going. The server asks the company before answering |  |
| POST | `/payments/{payment_id}/test-card/` | Sandbox only: chooses what the pretend payment company will say |  |
| POST | `/payments/webhook/` | The payment company tells us something changed | نعم |
| GET | `/wallet/` | My balance, what came in and went out in 30 days, and the latest lines |  |

## الفرق

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/teams/` | Every team, best record first, or a new one with me as captain | نعم |
| POST | `/teams/` | Every team, best record first, or a new one with me as captain |  |
| GET | `/teams/{team_id}/` | One team with its whole squad. Its leaders can change it | نعم |
| PATCH | `/teams/{team_id}/` | One team with its whole squad. Its leaders can change it |  |
| POST | `/teams/{team_id}/ask/` | Asks to join a team, or takes the request back |  |
| DELETE | `/teams/{team_id}/ask/` | Asks to join a team, or takes the request back |  |
| POST | `/teams/{team_id}/invite/` | Invites a player to the team I lead |  |
| POST | `/teams/{team_id}/leave/` | Leaves my team. A captain's place passes on |  |
| GET | `/teams/{team_id}/matches/` | Every match a team plays or played, newest first | نعم |
| PATCH | `/teams/{team_id}/players/{user_id}/` | Gives a player a role (captain only), or removes them from the team |  |
| DELETE | `/teams/{team_id}/players/{user_id}/` | Gives a player a role (captain only), or removes them from the team |  |
| GET | `/teams/requests/` | Open requests I sent, invitations I got, and requests to the team I lead |  |
| POST | `/teams/requests/{request_id}/` | Accepts or declines a request to my team, or an invitation to me |  |

## المباريات والتحديات

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/challenges/` | My team's challenges, sent and received, or a new one |  |
| POST | `/challenges/` | My team's challenges, sent and received, or a new one |  |
| DELETE | `/challenges/{challenge_id}/` | Takes back a challenge my team sent |  |
| POST | `/challenges/{challenge_id}/answer/` | Accepts a challenge, which makes the match, or declines it |  |
| POST | `/challenges/{challenge_id}/counter/` | Answers a challenge with another time |  |
| GET | `/matches/` | Coming matches and mine (coming and past), or a new match | نعم |
| POST | `/matches/` | Coming matches and mine (coming and past), or a new match |  |
| GET | `/matches/{match_id}/` | One match | نعم |
| POST | `/matches/{match_id}/cancel/` | Calls a match off, and gives its pitch back |  |
| PUT | `/matches/{match_id}/place/` | Takes a place in a match (PUT) or gives it up (DELETE) |  |
| DELETE | `/matches/{match_id}/place/` | Takes a place in a match (PUT) or gives it up (DELETE) |  |
| GET | `/matches/{match_id}/ratings/` | The marks I gave the players of a match, or new ones (1 to 10) |  |
| POST | `/matches/{match_id}/ratings/` | The marks I gave the players of a match, or new ones (1 to 10) |  |
| POST | `/matches/{match_id}/result/` | Enters the score, who scored, and the player of the match |  |
| POST | `/matches/{match_id}/result/answer/` | Confirms the score the other side entered, or objects to it |  |

## البطولات

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/tournaments/` | Tournaments that are open, running or ended in the last six months, or a | نعم |
| POST | `/tournaments/` | Tournaments that are open, running or ended in the last six months, or a |  |
| GET | `/tournaments/{tournament_id}/` | One tournament. Before it starts, its organiser can call it off | نعم |
| DELETE | `/tournaments/{tournament_id}/` | One tournament. Before it starts, its organiser can call it off |  |
| PUT | `/tournaments/{tournament_id}/entry/` | Signs the team I lead up (the fee is taken from my wallet), or pulls it |  |
| DELETE | `/tournaments/{tournament_id}/entry/` | Signs the team I lead up (the fee is taken from my wallet), or pulls it |  |
| PUT | `/tournaments/{tournament_id}/fixtures/{fixture_id}/` | Enters or corrects a score in a tournament of mine |  |
| POST | `/tournaments/{tournament_id}/start/` | Starts a tournament of mine before every place is taken |  |

## الرسائل

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/messages/{message_id}/` | One message; its sender can delete it for everyone |  |
| DELETE | `/messages/{message_id}/` | One message; its sender can delete it for everyone |  |
| POST | `/messages/{message_id}/reactions/` | Puts a reaction on a message, or takes the same one off |  |
| GET | `/threads/` | My conversations, newest first |  |
| GET | `/threads/{thread_id}/` | One conversation: look at it, pin, mute or mark it, or clear it |  |
| PATCH | `/threads/{thread_id}/` | One conversation: look at it, pin, mute or mark it, or clear it |  |
| DELETE | `/threads/{thread_id}/` | One conversation: look at it, pin, mute or mark it, or clear it |  |
| GET | `/threads/{thread_id}/messages/` | The messages of a conversation, newest first, or a new one |  |
| POST | `/threads/{thread_id}/messages/` | The messages of a conversation, newest first, or a new one |  |
| POST | `/threads/{thread_id}/read/` | Marks everything in a conversation as read |  |
| POST | `/threads/direct/` | The private conversation with someone, started if there is none |  |
| POST | `/threads/support/` | My conversation with the AjdabiyaPlay team |  |

## الإشعارات والدعم

| الطريقة | العنوان | ما يفعله | للزائر |
|---|---|---|---|
| GET | `/notifications/` | What happened to me, newest first. DELETE clears the list |  |
| DELETE | `/notifications/` | What happened to me, newest first. DELETE clears the list |  |
| DELETE | `/notifications/{notice_id}/` | Removes one notification from my list |  |
| POST | `/notifications/read/` | Marks some of my notifications as read, or all of them without `ids` |  |
| GET | `/tickets/` | My questions and reports, or a new one |  |
| POST | `/tickets/` | My questions and reports, or a new one |  |
