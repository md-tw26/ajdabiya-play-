import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';

/// Follow or unfollow one player; for a private account, ask to follow and
/// take the request back. Guests are asked to sign in first.
class FollowButton extends StatelessWidget {
  const FollowButton({super.key, required this.userId, this.size = UiButtonSize.sm, this.expand = false});

  final String userId;
  final UiButtonSize size;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.social, app.auth, app.directory],
      builder: (BuildContext context) {
        final FollowState state = app.social.followState(userId);
        final UserProfile user = app.directory.user(userId);
        return UiButton(
          label: switch (state) {
            FollowState.accepted => context.t('تمت المتابعة', 'Following'),
            FollowState.pending => context.t('طُلبت', 'Requested'),
            FollowState.none when user.followsMe => context.t('ردّ المتابعة', 'Follow back'),
            FollowState.none => context.t('متابعة', 'Follow'),
          },
          icon: switch (state) {
            FollowState.accepted => Icons.check_rounded,
            FollowState.pending => Icons.schedule_rounded,
            FollowState.none => null,
          },
          variant: state == FollowState.none ? UiButtonVariant.primary : UiButtonVariant.outline,
          size: size,
          expand: expand,
          onPressed: () {
            if (!requireAccount(context)) {
              return;
            }
            app.social.toggleFollow(userId);
          },
        );
      },
    );
  }
}
