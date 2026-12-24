// AjdabiyaPlay color system.
// Values mirror the AjdabiyaPlay design system; change them in both places together.

import 'app_palette.dart';
import 'material.dart';

/// One status in one theme.
///
/// Two faces, because no single red, green or blue works as both small text
/// and a filled chip on every surface:
///
/// * [color] is the ink — the status word, its icon, a dot — readable (AA) on
///   every surface of the theme.
/// * [solid] is the brief's exact value, for fills. Its label is [onSolid],
///   which is dark: white fails on all four status colors.
/// * [container] / [onContainer] is the quiet version for chips and banners.
///
/// A status never relies on color alone: pair it with a word or an icon.
@immutable
class StatusColors {
  const StatusColors({
    required this.color,
    required this.onColor,
    required this.solid,
    required this.onSolid,
    required this.container,
    required this.onContainer,
  });

  /// Ink: text, icons and dots on any surface.
  final Color color;

  /// Label when [color] itself is used as a fill.
  final Color onColor;

  /// The exact brand value. Fills, bars, calendar blocks.
  final Color solid;

  /// Label on [solid].
  final Color onSolid;

  /// Quiet tinted ground for chips and banners.
  final Color container;

  /// Text and icons on [container].
  final Color onContainer;

  static StatusColors lerp(StatusColors a, StatusColors b, double t) {
    return StatusColors(
      color: Color.lerp(a.color, b.color, t)!,
      onColor: Color.lerp(a.onColor, b.onColor, t)!,
      solid: Color.lerp(a.solid, b.solid, t)!,
      onSolid: Color.lerp(a.onSolid, b.onSolid, t)!,
      container: Color.lerp(a.container, b.container, t)!,
      onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StatusColors &&
        other.color == color &&
        other.onColor == onColor &&
        other.solid == solid &&
        other.onSolid == onSolid &&
        other.container == container &&
        other.onContainer == onContainer;
  }

  @override
  int get hashCode => Object.hash(color, onColor, solid, onSolid, container, onContainer);
}

/// Every color role that Material's [ColorScheme] has no slot for.
///
/// Read it with `context.appColors`. Brand purple, pink and the error ink live
/// in the color scheme; this holds the surfaces by their product names, the
/// three text levels, the single-job accents and the four statuses.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.backgroundSecondary,
    required this.surfaceCard,
    required this.surfaceElevated,
    required this.surfaceHighest,
    required this.border,
    required this.borderStrong,
    required this.outline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textInverse,
    required this.link,
    required this.like,
    required this.live,
    required this.badge,
    required this.onBadge,
    required this.rating,
    required this.energy,
    required this.verified,
    required this.onVerified,
    required this.online,
    required this.chart1,
    required this.chart2,
    required this.chart3,
    required this.chart4,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
  });

  /// Main background. The scaffold.
  final Color background;

  /// Secondary background: grouped sections, the admin sidebar.
  final Color backgroundSecondary;

  /// Cards, list tiles, input fields.
  final Color surfaceCard;

  /// Sheets, dialogs, menus, incoming chat bubbles, neutral buttons.
  final Color surfaceElevated;

  /// Pressed and inset fills. Only [textPrimary] and [textSecondary] go on it.
  final Color surfaceHighest;

  /// Hairlines and dividers on the background and on cards. Decorative.
  final Color border;

  /// Hairlines on elevated surfaces, where [border] disappears; seen story rings.
  final Color borderStrong;

  /// Boundaries of controls (inputs, outlined buttons): 3:1 on every surface.
  final Color outline;

  /// Important content.
  final Color textPrimary;

  /// Secondary information. AA on every surface.
  final Color textSecondary;

  /// Placeholders, disabled labels, large captions. 3:1 only — never for small text people must read.
  final Color textMuted;

  /// Text on a [textPrimary]-colored fill.
  final Color textInverse;

  /// Links, @mentions and #hashtags.
  final Color link;

  /// The like heart and the "new" dot. A graphic color.
  final Color like;

  /// The LIVE dot.
  final Color live;

  /// Unread counters.
  final Color badge;

  /// Digits on [badge].
  final Color onBadge;

  /// Rating stars and trophies. Always beside the number it stands for.
  final Color rating;

  /// Trending, challenges, streaks.
  final Color energy;

  /// The verified seal.
  final Color verified;

  /// The tick on [verified].
  final Color onVerified;

  /// The presence dot. Ring it with the surface color it sits on.
  final Color online;

  /// Chart series 1, and the color of every single-series chart.
  final Color chart1;

  /// Chart series 2.
  final Color chart2;

  /// Chart series 3.
  final Color chart3;

  /// Chart series 4. A fifth series folds into "Other" — never invent a fifth hue.
  final Color chart4;

  /// Success, confirmed bookings, wins, credits.
  final StatusColors success;

  /// Warnings and anything pending.
  final StatusColors warning;

  /// Errors, cancellations, losses, failed payments.
  final StatusColors error;

  /// Neutral system information, refunds.
  final StatusColors info;

  /// Booking confirmed — the brief's #22C55E family.
  StatusColors get bookingConfirmed => success;

  /// Booking pending — the brief's #F59E0B family.
  StatusColors get bookingPending => warning;

  /// Booking cancelled — the brief's #EF4444 family.
  StatusColors get bookingCancelled => error;

  /// The primary theme.
  static const AppColors dark = AppColors(
    background: AppPalette.neutral1000,
    backgroundSecondary: AppPalette.neutral950,
    surfaceCard: AppPalette.neutral900,
    surfaceElevated: AppPalette.neutral850,
    surfaceHighest: AppPalette.neutral750,
    border: AppPalette.neutral800,
    borderStrong: AppPalette.neutral700,
    outline: AppPalette.neutral500,
    textPrimary: AppPalette.neutral0,
    textSecondary: AppPalette.neutral400,
    textMuted: AppPalette.neutral500,
    textInverse: AppPalette.neutral1000,
    link: AppPalette.blue300,
    like: AppPalette.pink500,
    live: AppPalette.red500,
    badge: AppPalette.magenta500,
    onBadge: AppPalette.neutral0,
    rating: AppPalette.yellow500,
    energy: AppPalette.orange500,
    verified: AppPalette.blue500,
    onVerified: AppPalette.neutral0,
    online: AppPalette.success500,
    chart1: AppPalette.purple400,
    chart2: AppPalette.orange600,
    chart3: AppPalette.blue400,
    chart4: AppPalette.pink400,
    success: StatusColors(
      color: AppPalette.success500,
      onColor: AppPalette.success950,
      solid: AppPalette.success500,
      onSolid: AppPalette.success950,
      container: AppPalette.success900,
      onContainer: AppPalette.success200,
    ),
    warning: StatusColors(
      color: AppPalette.warning500,
      onColor: AppPalette.warning950,
      solid: AppPalette.warning500,
      onSolid: AppPalette.warning950,
      container: AppPalette.warning900,
      onContainer: AppPalette.warning200,
    ),
    error: StatusColors(
      color: AppPalette.error300,
      onColor: AppPalette.error950,
      solid: AppPalette.error500,
      onSolid: AppPalette.error950,
      container: AppPalette.error900,
      onContainer: AppPalette.error200,
    ),
    info: StatusColors(
      color: AppPalette.info300,
      onColor: AppPalette.info950,
      solid: AppPalette.info500,
      onSolid: AppPalette.info950,
      container: AppPalette.info900,
      onContainer: AppPalette.info200,
    ),
  );

  /// The light theme.
  static const AppColors light = AppColors(
    background: AppPalette.neutral0,
    backgroundSecondary: AppPalette.neutral50,
    surfaceCard: AppPalette.neutral100,
    surfaceElevated: AppPalette.neutral150,
    surfaceHighest: AppPalette.neutral200,
    border: AppPalette.neutral300,
    borderStrong: AppPalette.neutral350,
    outline: AppPalette.neutral500,
    textPrimary: AppPalette.neutral1000,
    textSecondary: AppPalette.neutral600,
    textMuted: AppPalette.neutral500,
    textInverse: AppPalette.neutral0,
    link: AppPalette.blue600,
    like: AppPalette.pink500,
    live: AppPalette.red500,
    badge: AppPalette.magenta500,
    onBadge: AppPalette.neutral0,
    rating: AppPalette.yellow600,
    energy: AppPalette.orange700,
    verified: AppPalette.blue500,
    onVerified: AppPalette.neutral0,
    online: AppPalette.success600,
    chart1: AppPalette.purple500,
    chart2: AppPalette.orange600,
    chart3: AppPalette.blue500,
    chart4: AppPalette.pink500,
    success: StatusColors(
      color: AppPalette.success700,
      onColor: AppPalette.neutral0,
      solid: AppPalette.success500,
      onSolid: AppPalette.success950,
      container: AppPalette.success100,
      onContainer: AppPalette.success900,
    ),
    warning: StatusColors(
      color: AppPalette.warning700,
      onColor: AppPalette.neutral0,
      solid: AppPalette.warning500,
      onSolid: AppPalette.warning950,
      container: AppPalette.warning100,
      onContainer: AppPalette.warning900,
    ),
    error: StatusColors(
      color: AppPalette.error700,
      onColor: AppPalette.neutral0,
      solid: AppPalette.error500,
      onSolid: AppPalette.error950,
      container: AppPalette.error100,
      onContainer: AppPalette.error900,
    ),
    info: StatusColors(
      color: AppPalette.info700,
      onColor: AppPalette.neutral0,
      solid: AppPalette.info500,
      onSolid: AppPalette.info950,
      container: AppPalette.info100,
      onContainer: AppPalette.info900,
    ),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? backgroundSecondary,
    Color? surfaceCard,
    Color? surfaceElevated,
    Color? surfaceHighest,
    Color? border,
    Color? borderStrong,
    Color? outline,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textInverse,
    Color? link,
    Color? like,
    Color? live,
    Color? badge,
    Color? onBadge,
    Color? rating,
    Color? energy,
    Color? verified,
    Color? onVerified,
    Color? online,
    Color? chart1,
    Color? chart2,
    Color? chart3,
    Color? chart4,
    StatusColors? success,
    StatusColors? warning,
    StatusColors? error,
    StatusColors? info,
  }) {
    return AppColors(
      background: background ?? this.background,
      backgroundSecondary: backgroundSecondary ?? this.backgroundSecondary,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHighest: surfaceHighest ?? this.surfaceHighest,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      outline: outline ?? this.outline,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textInverse: textInverse ?? this.textInverse,
      link: link ?? this.link,
      like: like ?? this.like,
      live: live ?? this.live,
      badge: badge ?? this.badge,
      onBadge: onBadge ?? this.onBadge,
      rating: rating ?? this.rating,
      energy: energy ?? this.energy,
      verified: verified ?? this.verified,
      onVerified: onVerified ?? this.onVerified,
      online: online ?? this.online,
      chart1: chart1 ?? this.chart1,
      chart2: chart2 ?? this.chart2,
      chart3: chart3 ?? this.chart3,
      chart4: chart4 ?? this.chart4,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) {
      return this;
    }
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      backgroundSecondary: Color.lerp(backgroundSecondary, other.backgroundSecondary, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceHighest: Color.lerp(surfaceHighest, other.surfaceHighest, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textInverse: Color.lerp(textInverse, other.textInverse, t)!,
      link: Color.lerp(link, other.link, t)!,
      like: Color.lerp(like, other.like, t)!,
      live: Color.lerp(live, other.live, t)!,
      badge: Color.lerp(badge, other.badge, t)!,
      onBadge: Color.lerp(onBadge, other.onBadge, t)!,
      rating: Color.lerp(rating, other.rating, t)!,
      energy: Color.lerp(energy, other.energy, t)!,
      verified: Color.lerp(verified, other.verified, t)!,
      onVerified: Color.lerp(onVerified, other.onVerified, t)!,
      online: Color.lerp(online, other.online, t)!,
      chart1: Color.lerp(chart1, other.chart1, t)!,
      chart2: Color.lerp(chart2, other.chart2, t)!,
      chart3: Color.lerp(chart3, other.chart3, t)!,
      chart4: Color.lerp(chart4, other.chart4, t)!,
      success: StatusColors.lerp(success, other.success, t),
      warning: StatusColors.lerp(warning, other.warning, t),
      error: StatusColors.lerp(error, other.error, t),
      info: StatusColors.lerp(info, other.info, t),
    );
  }
}

/// `context.appColors.surfaceCard`, `context.appColors.success.container`, …
extension AppColorsContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}
