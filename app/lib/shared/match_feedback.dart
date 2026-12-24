import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Joins a match and says what happened: the same words wherever the button
/// lives.
Future<void> joinMatch(BuildContext context, String matchId) async {
  if (!requireAccount(context)) {
    return;
  }
  final Outcome<MatchGame> r = await context.app.matches.join(matchId);
  if (context.mounted && !showFailure(context, r)) {
    UiToast.success(
      context.t('انضممت إلى المباراة', 'You joined the match'),
      description: context.t('ستجد محادثة المباراة في رسائلك.', 'Its chat is now in your messages.'),
    );
  }
}
