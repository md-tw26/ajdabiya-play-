import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/features/home/post_screens.dart';
import 'package:ajdabiya_play/features/manage/manage_pitch_screen.dart';
import 'package:ajdabiya_play/features/manage/my_pitches_screen.dart';
import 'package:ajdabiya_play/features/messages/chat_screen.dart';
import 'package:ajdabiya_play/features/notifications/notifications_screen.dart';
import 'package:ajdabiya_play/features/play/booking/my_bookings_screen.dart';
import 'package:ajdabiya_play/features/play/matches/match_screen.dart';
import 'package:ajdabiya_play/features/play/teams/challenges_screen.dart';
import 'package:ajdabiya_play/features/play/teams/team_screen.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_screen.dart';
import 'package:ajdabiya_play/features/play/venues/venue_screen.dart';
import 'package:ajdabiya_play/features/profile/edit_profile_screen.dart';
import 'package:ajdabiya_play/features/profile/profile_screen.dart';
import 'package:ajdabiya_play/features/settings/info_pages.dart';
import 'package:ajdabiya_play/features/settings/settings_screen.dart';
import 'package:ajdabiya_play/features/support/support_screen.dart';
import 'package:ajdabiya_play/features/wallet/wallet_screen.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/state/chat_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Where taps lead. Screens call these instead of building routes, so a
/// destination changes in one place.
///
/// [pushScreen] is for the small sub-screens of one feature (Settings →
/// Devices) that no other part of the app opens.
Future<T?> pushScreen<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: (BuildContext context) => screen));

/// A person's profile; your own opens the Me tab.
void openProfile(BuildContext context, String userId) {
  final AppState app = context.app;
  if (userId == app.auth.myId) {
    Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    app.tab.value = AppTab.profile;
    return;
  }
  pushScreen<void>(context, ProfileScreen(userId: userId));
}

/// An `@username` in a post or a message. Someone the app has not met yet is
/// looked up first.
Future<void> openMention(BuildContext context, String handle) async {
  final AppState app = context.app;
  final String known = app.directory.byUsername(handle)?.id ?? '';
  if (known.isNotEmpty) {
    openProfile(context, known);
    return;
  }
  final Outcome<String> found = await app.social.findPerson(handle);
  if (context.mounted && !showFailure(context, found) && found.value!.isNotEmpty) {
    openProfile(context, found.value!);
  }
}

/// A hashtag: every post that uses it.
void openHashtag(BuildContext context, String tag) => pushScreen<void>(context, HashtagScreen(tag: tag));

/// A post on its own screen, with its comments.
void openPost(BuildContext context, String postId) => pushScreen<void>(context, PostScreen(postId: postId));

/// A tournament: overview, fixtures, table, scorers and the way to sign a team
/// up.
void openTournament(BuildContext context, String tournamentId) =>
    pushScreen<void>(context, TournamentScreen(tournamentId: tournamentId));

/// The person's notifications. Guests are asked to sign in first.
void openNotifications(BuildContext context) {
  if (!requireAccount(
    context,
    reason: context.t('سجّل الدخول لترى إشعاراتك.', 'Sign in to see your notifications.'),
  )) {
    return;
  }
  pushScreen<void>(context, const NotificationsScreen());
}

void openSettings(BuildContext context) => pushScreen<void>(context, const SettingsScreen());

void openEditProfile(BuildContext context) => pushScreen<void>(context, const EditProfileScreen());

/// The wallet. Guests are asked to sign in first.
void openWallet(BuildContext context) {
  if (!requireAccount(
    context,
    reason: context.t('سجّل الدخول لترى محفظتك.', 'Sign in to see your wallet.'),
  )) {
    return;
  }
  pushScreen<void>(context, const WalletScreen());
}

/// Help centre, contact form and the person's requests. Open to guests: they
/// can read the answers and are asked to sign in only to write.
void openSupport(BuildContext context) => pushScreen<void>(context, const SupportScreen());

/// Terms of use, the privacy policy or the About page.
void openInfoPage(BuildContext context, InfoPage page) =>
    pushScreen<void>(context, InfoPageScreen(page: page));

/// The person's bookings. Guests are asked to sign in first.
void openMyBookings(BuildContext context) {
  if (!requireAccount(
    context,
    reason: context.t('سجّل الدخول لترى حجوزاتك.', 'Sign in to see your bookings.'),
  )) {
    return;
  }
  pushScreen<void>(context, const MyBookingsScreen());
}

/// A pitch: details, free hours, reviews and the way to book it.
void openVenue(BuildContext context, String venueId) =>
    pushScreen<void>(context, VenueScreen(venueId: venueId));

/// The pitches the person owns or works at.
void openMyPitches(BuildContext context) => pushScreen<void>(context, const MyPitchesScreen());

/// Running one of them: bookings, figures, staff.
void openManagePitch(BuildContext context, String pitchId) =>
    pushScreen<void>(context, ManagePitchScreen(pitchId: pitchId));

/// A team: record, players, requests and the way to join or challenge it.
void openTeam(BuildContext context, String teamId) => pushScreen<void>(context, TeamScreen(teamId: teamId));

/// The challenges the person's team sent and received. Guests are asked to
/// sign in first.
void openChallenges(BuildContext context, {int tab = 0}) {
  if (!requireAccount(
    context,
    reason: context.t('سجّل الدخول لترى تحدّيات فريقك.', 'Sign in to see your team\'s challenges.'),
  )) {
    return;
  }
  pushScreen<void>(context, ChallengesScreen(initialTab: tab));
}

/// An existing conversation.
void openChat(BuildContext context, String threadId) =>
    pushScreen<void>(context, ChatScreen(threadId: threadId));

/// The one-to-one chat with [userId], started if there is none yet. Guests
/// are asked to sign in first.
Future<void> openDirectChat(BuildContext context, String userId) async {
  final AppState app = context.app;
  if (userId == app.auth.myId ||
      !requireAccount(
        context,
        reason: context.t('سجّل الدخول لتراسل اللاعبين.', 'Sign in to message players.'),
      )) {
    return;
  }
  final Outcome<ChatThread> chat = await app.chat.openDirect(userId);
  if (context.mounted && !showFailure(context, chat)) {
    openChat(context, chat.value!.id);
  }
}

/// The chat of a team or a match the person is in.
Future<void> openGroupChat(BuildContext context, String refId) async {
  final ChatController chat = context.app.chat;
  if (chat.threadFor(refId) == null) {
    await chat.loadInbox(); // Joined a moment ago.
  }
  final ChatThread? thread = chat.threadFor(refId);
  if (!context.mounted) {
    return;
  }
  if (thread == null) {
    UiToast.info(context.t('هذه المحادثة غير متاحة لك', 'This chat is not open to you'));
  } else {
    openChat(context, thread.id);
  }
}

/// A match: players, the way to join, its chat and its result.
void openMatch(BuildContext context, String matchId) =>
    pushScreen<void>(context, MatchScreen(matchId: matchId));
