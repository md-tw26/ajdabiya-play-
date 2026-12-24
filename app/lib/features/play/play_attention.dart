import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';

/// What is waiting for the person in the Play tab: results to confirm,
/// challenges to answer and players asking to join their team. It feeds the
/// counters on the bottom bar and on the sections of the tab.
class PlayAttention {
  const PlayAttention({this.matches = 0, this.teams = 0});

  /// Nothing waits for a guest.
  factory PlayAttention.of(AppState app) {
    if (app.auth.isGuest) {
      return const PlayAttention();
    }
    final Team? mine = app.teams.myTeam;
    final int requests = mine != null && app.teams.canManage(mine) ? app.teams.pendingFor(mine.id).length : 0;
    return PlayAttention(
      matches: app.matches.awaitingMyConfirmation.length,
      teams: mine == null ? app.teams.invitations.length : app.matches.incoming.length + requests,
    );
  }

  /// Results the other side entered and you have to confirm.
  final int matches;

  /// Challenges to answer, join requests to review, or invitations to a team.
  final int teams;

  int get total => matches + teams;
}
