// AjdabiyaPlay UI kit — shadcn/ui tokens, mapped onto the brand color system.
//
// shadcn/ui names its colors by job (background, card, muted, accent, border,
// input, ring…). This file gives every one of those jobs a value taken from
// the AjdabiyaPlay palette, in both themes, so the kit reads like shadcn and
// looks like AjdabiyaPlay.

import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';

/// shadcn radii: `--radius` is 10px; sm = r−4, md = r−2, lg = r, xl = r+4.
abstract final class UiRadius {
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 10;
  static const double xl = 14;
  static const double xxl = 20;

  static const BorderRadius rSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius rMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius rLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius rXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius rXxl = BorderRadius.all(Radius.circular(xxl));
}

abstract final class UiMotion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration base = Duration(milliseconds: 180);
  static const Duration slow = Duration(milliseconds: 280);
  static const Curve curve = Curves.easeOutCubic;
}

/// The widest a phone-style column grows on a big screen.
abstract final class UiLayout {
  static const double column = 640;
  static const double narrow = 460;
  static const double wideBreakpoint = 900;
}

/// shadcn's semantic colors for the current theme.
@immutable
class UiPalette {
  const UiPalette({
    required this.dark,
    required this.background,
    required this.foreground,
    required this.card,
    required this.popover,
    required this.muted,
    required this.mutedForeground,
    required this.subtle,
    required this.accent,
    required this.border,
    required this.borderStrong,
    required this.input,
    required this.ring,
    required this.primary,
    required this.primaryForeground,
    required this.primaryInk,
    required this.destructive,
    required this.destructiveFill,
    required this.onDestructiveFill,
  });

  factory UiPalette.of(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppColors c = theme.extension<AppColors>()!;
    final ColorScheme s = theme.colorScheme;
    final bool dark = s.brightness == Brightness.dark;
    return UiPalette(
      dark: dark,
      background: c.background,
      foreground: c.textPrimary,
      // Dark: a raised grey card. Light: a white card with a hairline.
      card: dark ? c.surfaceCard : c.background,
      popover: dark ? c.surfaceElevated : c.background,
      muted: dark ? c.surfaceElevated : c.surfaceCard,
      mutedForeground: c.textSecondary,
      subtle: c.backgroundSecondary,
      accent: dark ? c.surfaceHighest : c.surfaceElevated,
      border: c.border,
      borderStrong: c.borderStrong,
      // Control boundaries keep the 3:1 contrast the color system promises.
      input: c.outline,
      ring: s.primary,
      primary: s.primaryContainer,
      primaryForeground: s.onPrimaryContainer,
      primaryInk: s.primary,
      destructive: c.error.color,
      destructiveFill: c.error.solid,
      onDestructiveFill: c.error.onSolid,
    );
  }

  final bool dark;
  final Color background;
  final Color foreground;
  final Color card;
  final Color popover;
  final Color muted;
  final Color mutedForeground;

  /// A grouped section on the page: a hair off the background.
  final Color subtle;

  /// Hover and pressed fills.
  final Color accent;
  final Color border;
  final Color borderStrong;

  /// The boundary of an input or outlined button.
  final Color input;
  final Color ring;

  /// Brand purple fill and its label.
  final Color primary;
  final Color primaryForeground;

  /// Brand purple as readable ink (links, selected text).
  final Color primaryInk;
  final Color destructive;
  final Color destructiveFill;
  final Color onDestructiveFill;

  static const Color transparent = Color(0x00000000);

  List<BoxShadow> get shadowXs => dark
      ? const <BoxShadow>[]
      : const <BoxShadow>[BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))];

  List<BoxShadow> get shadowSm => dark
      ? const <BoxShadow>[]
      : const <BoxShadow>[
          BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1)),
          BoxShadow(color: Color(0x0F000000), blurRadius: 2, offset: Offset(0, 1)),
        ];

  List<BoxShadow> get shadowLg => <BoxShadow>[
    BoxShadow(color: Color(dark ? 0x99000000 : 0x24000000), blurRadius: 28, offset: const Offset(0, 10)),
  ];

  /// The focus ring: a 3px halo of [ring] at 45% — shadcn's `ring-[3px] ring-ring/50`.
  List<BoxShadow> focusRing([Color? color]) => <BoxShadow>[
    BoxShadow(color: (color ?? ring).withValues(alpha: 0.45), spreadRadius: 3),
  ];

  /// The fill of a control that wears a [focusRing]: opaque, because the ring
  /// is a shadow and would shine through a see-through one.
  Color solid(Color fill) => fill.a == 1 ? fill : Color.alphaBlend(fill, background);
}

extension UiContext on BuildContext {
  UiPalette get ui => UiPalette.of(this);

  bool get isRtl => Directionality.of(this) == TextDirection.rtl;

  bool get isArabic => Localizations.localeOf(this).languageCode == 'ar';

  Size get screenSize => MediaQuery.sizeOf(this);

  bool get isWide => MediaQuery.sizeOf(this).width >= UiLayout.wideBreakpoint;

  TextTheme get _tt => Theme.of(this).textTheme;

  // Typography, named like shadcn's: heading, title, body, small, muted.
  TextStyle get tHero => _tt.displaySmall!;
  TextStyle get tH1 => _tt.headlineLarge!;
  TextStyle get tH2 => _tt.headlineMedium!;
  TextStyle get tH3 => _tt.headlineSmall!;
  TextStyle get tTitle => _tt.titleLarge!;
  TextStyle get tSubtitle => _tt.titleMedium!;
  TextStyle get tLabel => _tt.titleSmall!;
  TextStyle get tBody => _tt.bodyMedium!;
  TextStyle get tBodyLg => _tt.bodyLarge!;
  TextStyle get tSmall => _tt.bodySmall!;
  TextStyle get tMuted => _tt.bodyMedium!.copyWith(color: appColors.textSecondary);
  TextStyle get tMutedSm => _tt.bodySmall!.copyWith(color: appColors.textSecondary);
}
