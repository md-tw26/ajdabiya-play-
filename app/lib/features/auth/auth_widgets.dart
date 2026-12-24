import 'dart:math' as math;

import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/auth/auth_backdrop.dart';
import 'package:ajdabiya_play/shared/widgets/app_toggles.dart';
import 'package:ajdabiya_play/shared/widgets/inline_link.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';

/// The frame of every sign-in screen.
///
/// Narrow screens get one centered column under a bar (wordmark, language,
/// theme). From 900px up the brand panel takes the start side and the form
/// keeps the other.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.child, this.onBack, this.maxWidth = 420});

  final Widget child;

  /// Shows a back arrow in the bar.
  final VoidCallback? onBack;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Scaffold(
      backgroundColor: p.background,
      body: AuthBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final bool wide = box.maxWidth >= UiLayout.wideBreakpoint;
              final Widget pane = _FormPane(
                onBack: onBack,
                maxWidth: maxWidth,
                showBrand: !wide,
                child: child,
              );
              if (!wide) {
                return pane;
              }
              return Row(
                children: <Widget>[
                  const Expanded(
                    flex: 11,
                    child: Padding(padding: EdgeInsets.all(16), child: AuthShowcase()),
                  ),
                  Expanded(flex: 10, child: pane),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FormPane extends StatelessWidget {
  const _FormPane({
    required this.child,
    required this.onBack,
    required this.maxWidth,
    required this.showBrand,
  });

  final Widget child;
  final VoidCallback? onBack;
  final double maxWidth;
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(
            children: <Widget>[
              if (onBack != null)
                UiIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: context.t('رجوع', 'Back'),
                  onPressed: onBack,
                ),
              if (showBrand)
                const Padding(padding: EdgeInsetsDirectional.only(start: 8), child: Wordmark(fontSize: 20)),
              const Spacer(),
              const LanguageToggle(),
              const SizedBox(width: 2),
              const ThemeToggle(),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              return SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 40)),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// A title, a muted line under it and, optionally, an icon above.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, this.subtitle, this.icon});

  final String title;
  final String? subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (icon != null) ...<Widget>[UiIconBox(icon!, size: 48), const SizedBox(height: 16)],
        Text(title, style: context.tH2),
        if (subtitle != null) ...<Widget>[const SizedBox(height: 6), Text(subtitle!, style: context.tMuted)],
      ],
    );
  }
}

/// "Step 2 of 3" with a gradient bar.
class AuthSteps extends StatelessWidget {
  const AuthSteps({super.key, required this.step, required this.total});

  /// Zero-based.
  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          context.t('الخطوة ${step + 1} من $total', 'Step ${step + 1} of $total'),
          style: context.tMutedSm,
        ),
        const SizedBox(height: 8),
        UiProgress(value: (step + 1) / total, gradient: true),
      ],
    );
  }
}

/// Four bars and a word: how strong the password is.
class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final int score = passwordStrength(password);
    final AppColors c = context.appColors;
    final UiPalette p = context.ui;
    final Color active = switch (score) {
      <= 1 => c.error.color,
      2 => c.warning.color,
      3 => c.info.color,
      _ => c.success.color,
    };
    final String label = switch (score) {
      0 => context.t('8 أحرف على الأقل، بحروف وأرقام', 'At least 8 characters, letters and numbers'),
      1 => context.t('ضعيفة', 'Weak'),
      2 => context.t('مقبولة', 'Fair'),
      3 => context.t('جيدة', 'Good'),
      _ => context.t('قوية', 'Strong'),
    };
    return Semantics(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(end: i < 3 ? 4 : 0),
                    child: AnimatedContainer(
                      duration: UiMotion.base,
                      height: 4,
                      decoration: BoxDecoration(
                        color: i < score ? active : p.muted,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(label, style: score == 0 ? context.tMutedSm : context.tSmall.copyWith(color: active)),
        ],
      ),
    );
  }
}

/// "Don't have an account? Sign up".
class AuthLinkRow extends StatelessWidget {
  const AuthLinkRow({super.key, required this.prompt, required this.action, required this.onTap});

  final String prompt;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: <Widget>[
        Text(prompt, style: context.tMuted),
        InlineLink(label: action, onTap: onTap),
      ],
    );
  }
}

/// Fades between steps with the new one pinned to the top, so a taller step
/// does not jump while the old one leaves.
Widget topFadeLayout(Widget? current, List<Widget> previous) =>
    Stack(alignment: Alignment.topCenter, children: <Widget>[...previous, ?current]);

/// `0:27`: seconds as minutes and seconds.
String clockMmSs(int seconds) {
  final int s = math.max(0, seconds);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// The icon that stands for an account type.
IconData roleIcon(AccountRole role) => switch (role) {
  AccountRole.player => Icons.sports_soccer_rounded,
  AccountRole.captain => Icons.shield_outlined,
  AccountRole.venueOwner => Icons.stadium_outlined,
  AccountRole.organizer => Icons.emoji_events_outlined,
  AccountRole.venueEmployee => Icons.badge_outlined,
  AccountRole.admin => Icons.admin_panel_settings_outlined,
};
