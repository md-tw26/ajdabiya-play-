import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// What the team's leaders can do about one member: open the profile, make
/// them vice captain, hand over the captaincy, or remove them.
Future<void> showMemberSheet(BuildContext context, Team team, TeamMember member) {
  final UserProfile user = context.app.directory.user(member.userId);
  return showUiSheet<void>(
    context,
    title: user.displayName(arabic: context.isArabic),
    builder: (BuildContext ctx) => _MemberActions(team: team, member: member),
  );
}

class _MemberActions extends StatelessWidget {
  const _MemberActions({required this.team, required this.member});

  final Team team;
  final TeamMember member;

  /// Tells the server, then closes the sheet and says what happened.
  Future<void> _do(BuildContext context, Future<Outcome<void>> Function() action, String done) async {
    final NavigatorState nav = Navigator.of(context);
    final Outcome<void> r = await action();
    if (context.mounted && !showFailure(context, r)) {
      nav.pop();
      UiToast.success(done);
    }
  }

  Future<void> _confirmThen(
    BuildContext context, {
    required String title,
    required String description,
    required String confirm,
    required Future<Outcome<void>> Function() action,
    required String done,
    bool destructive = false,
  }) async {
    final bool yes = await showUiConfirm(
      context,
      title: title,
      description: description,
      confirmLabel: confirm,
      cancelLabel: context.t('رجوع', 'Back'),
      destructive: destructive,
    );
    if (yes && context.mounted) {
      await _do(context, action, done);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UserProfile user = app.directory.user(member.userId);
    final String name = user.displayName(arabic: context.isArabic);
    final bool captain = app.teams.isCaptain(team);
    final bool isVice = member.role == TeamRole.vice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiGroup(
          children: <Widget>[
            UiItem(
              leading: const UiIconBox(Icons.person_outline_rounded),
              title: context.t('افتح الملف الشخصي', 'Open profile'),
              onTap: () {
                Navigator.of(context).pop();
                openProfile(context, member.userId);
              },
            ),
            if (captain)
              UiItem(
                leading: const UiIconBox(Icons.military_tech_rounded),
                title: isVice
                    ? context.t('إزالة نيابة القائد', 'Remove vice captain')
                    : context.t('تعيينه نائباً للقائد', 'Make vice captain'),
                subtitle: context.t(
                  'نائب واحد في الفريق ويرد على الطلبات والتحدّيات.',
                  'One vice captain who answers requests and challenges.',
                ),
                onTap: () => _do(
                  context,
                  () => app.teams.setRole(team.id, member.userId, isVice ? TeamRole.player : TeamRole.vice),
                  isVice
                      ? context.t('أُزيلت النيابة', 'Vice captain removed')
                      : context.t('عُيّن $name نائباً للقائد', '$name is now vice captain'),
                ),
              ),
            if (captain)
              UiItem(
                leading: const UiIconBox(Icons.swap_horiz_rounded),
                title: context.t('تسليمه القيادة', 'Hand over the captaincy'),
                subtitle: context.t('تصبح لاعباً عادياً في الفريق.', 'You become a regular player.'),
                onTap: () => _confirmThen(
                  context,
                  title: context.t('تسليم القيادة إلى $name؟', 'Make $name the captain?'),
                  description: context.t(
                    'لن تتمكن من التراجع إلا بموافقته.',
                    'You can only get it back if they agree.',
                  ),
                  confirm: context.t('سلّم القيادة', 'Hand over'),
                  action: () => app.teams.setRole(team.id, member.userId, TeamRole.captain),
                  done: context.t('انتقلت القيادة إلى $name', '$name is the new captain'),
                ),
              ),
            UiItem(
              leading: const UiIconBox(Icons.person_remove_outlined),
              title: context.t('إزالته من الفريق', 'Remove from team'),
              destructive: true,
              onTap: () => _confirmThen(
                context,
                title: context.t('إزالة $name من الفريق؟', 'Remove $name from the team?'),
                description: context.t('يمكنه طلب الانضمام من جديد.', 'They can ask to join again.'),
                confirm: context.t('أزله', 'Remove'),
                destructive: true,
                action: () => app.teams.removeMember(team.id, member.userId),
                done: context.t('أُزيل $name', '$name was removed'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
