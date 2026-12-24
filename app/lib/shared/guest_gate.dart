import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';

/// Guests can look around; anything that needs an account calls this first.
///
/// Returns true when the person is signed in. For a guest it opens a sheet
/// that leads to sign-in and returns false, so the caller stops:
///
/// ```dart
/// onPressed: () { if (!requireAccount(context)) return; … }
/// ```
bool requireAccount(BuildContext context, {String? reason}) {
  if (!context.app.auth.isGuest) {
    return true;
  }
  showUiSheet<void>(
    context,
    title: context.t('سجّل الدخول للمتابعة', 'Sign in to continue'),
    description:
        reason ??
        context.t(
          'تحتاج حساباً لتتفاعل مع اللاعبين وتحجز وتنضم للمباريات.',
          'You need an account to interact, book and join matches.',
        ),
    builder: (BuildContext ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiButton(
          label: ctx.t('تسجيل الدخول أو إنشاء حساب', 'Sign in or create an account'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          onPressed: () {
            Navigator.of(ctx).pop();
            context.app.auth.signOut();
          },
        ),
        const SizedBox(height: 8),
        UiButton(
          label: ctx.t('متابعة التصفح', 'Keep browsing'),
          variant: UiButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ],
    ),
  );
  return false;
}
