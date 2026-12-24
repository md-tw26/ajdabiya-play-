import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/state/app_settings.dart';

/// Changes the app's language here and, for the alerts the server writes, on
/// the account too.
void changeLanguage(BuildContext context, String code) {
  final AppState app = context.app;
  app.settings.setLanguage(code);
  unawaited(app.auth.rememberLanguage(code));
}

/// "English" / "العربية": flips the whole app between the two languages.
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key, this.compact = false});

  /// An icon only, for tight bars.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool arabic = context.isArabic;
    void toggle() => changeLanguage(context, arabic ? 'en' : 'ar');
    final String tooltip = arabic ? 'Switch to English' : 'التبديل إلى العربية';
    if (compact) {
      return UiIconButton(icon: Icons.translate_rounded, tooltip: tooltip, onPressed: toggle);
    }
    return UiButton(
      label: arabic ? 'English' : 'العربية',
      icon: Icons.language_rounded,
      variant: UiButtonVariant.ghost,
      size: UiButtonSize.sm,
      semanticLabel: tooltip,
      onPressed: toggle,
    );
  }
}

/// Dark / light switch. Dark is the default, as in the brand brief.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final AppSettings settings = context.app.settings;
    return UiIconButton(
      icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      tooltip: dark ? context.t('المظهر الفاتح', 'Light mode') : context.t('المظهر الداكن', 'Dark mode'),
      onPressed: () => settings.setTheme(dark ? ThemeMode.light : ThemeMode.dark),
    );
  }
}
