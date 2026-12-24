import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/support/ticket_sheet.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Opens what a notification is about, and marks it read. What it is about
/// may have been deleted since; the screen that opens says so.
void openNotification(BuildContext context, AppNotification n) {
  final AppState app = context.app;
  app.notifications.markRead(n);
  final String ref = n.refId ?? '';
  final String actor = n.actorId ?? '';
  switch (n.refType) {
    case 'post' || 'recruit':
      // A "player wanted" request: the person who asked matters most.
      if (n.refType == 'recruit' && actor.isNotEmpty) {
        openProfile(context, actor);
      } else {
        openPost(context, ref);
      }
    case 'user' || 'followRequest':
      if (actor.isNotEmpty) {
        openProfile(context, actor);
      }
    case 'team':
      openTeam(context, ref);
    case 'teamRequest':
      final JoinRequest? request = app.teams.requestById(ref);
      final String teamId = request?.teamId ?? app.teams.myTeam?.id ?? '';
      if (teamId.isNotEmpty) {
        openTeam(context, teamId);
      } else if (actor.isNotEmpty) {
        openProfile(context, actor);
      }
    case 'challenge':
      final Challenge? c = app.matches.challengeById(ref);
      final bool received = c == null || c.toTeamId == app.teams.myTeam?.id;
      openChallenges(context, tab: c != null && c.status != ChallengeStatus.pending ? 2 : (received ? 0 : 1));
    case 'match':
      openMatch(context, ref);
    case 'booking':
      openMyBookings(context);
    case 'venueBooking' || 'venue':
      openMyPitches(context);
    case 'tournament':
      openTournament(context, ref);
    case 'wallet':
      openWallet(context);
    case 'ticket':
      app.support.loadTickets();
      showTicketSheet(context, ref);
  }
}

/// Accept or decline from the notification itself.
Future<void> answerNotification(BuildContext context, AppNotification n, {required bool accept}) async {
  final AppState app = context.app;
  final String ref = n.refId ?? '';
  final bool invited = app.teams.requestById(ref)?.isInvite ?? false;
  final Outcome<Object?> r = await switch (n.refType) {
    'followRequest' => app.social.answerFollow(ref, accept: accept),
    'recruit' => app.social.answerRecruit(ref, accept: accept),
    'teamRequest' => app.teams.respond(ref, accept: accept),
    'challenge' => app.matches.respond(ref, accept: accept),
    _ => Future<Outcome<Object?>>.value(const Outcome<Object?>.ok(null)),
  };
  if (!r.ok) {
    if (context.mounted) {
      showFailure(context, r);
    }
    await app.notifications.load(); // Answered elsewhere, or withdrawn.
    return;
  }
  app.notifications.settle(n, accepted: accept);
  if (!context.mounted) {
    return;
  }
  if (!accept) {
    UiToast.info(context.t('تم الرفض', 'Declined'));
    return;
  }
  UiToast.success(switch (n.refType) {
    'followRequest' => context.t('أصبح يتابعك', 'They now follow you'),
    'recruit' => context.t(
      'قبلت اللاعب. راسله لتتفقا.',
      'Player accepted. Message them to agree on the details.',
    ),
    'teamRequest' =>
      invited
          ? context.t('انضممت إلى الفريق', 'You joined the team')
          : context.t('انضم اللاعب إلى فريقك', 'The player joined your team'),
    'challenge' => context.t('قُبل التحدي وأُنشئت المباراة', 'Challenge accepted, the match is created'),
    _ => context.t('تم القبول', 'Accepted'),
  });
}
