// AjdabiyaPlay color system.
// Values mirror the AjdabiyaPlay design system; change them in both places together.

import 'app_palette.dart';
import 'material.dart';

/// The Material 3 color schemes.
///
/// How the brand maps onto Material's roles:
///
/// * **primary** is the interactive ink — text buttons, focus, sliders,
///   progress. On black, the brand purple (#833AB4) is only 3.2:1, too dark to
///   read, so the dark scheme uses its lighter step here and keeps the exact
///   brand purple for fills.
/// * **primaryContainer / onPrimaryContainer** is that fill: the exact brand
///   purple with white text (6.5:1), identical in both themes. Filled buttons,
///   the FAB and avatars with initials use it.
/// * **secondary** is the same purple, quieter: selected chips, the navigation
///   indicator, segmented buttons.
/// * **tertiary** is pink, the social accent.
/// * **error** is the readable error ink. The brief's exact #EF4444 is
///   `context.appColors.error.solid`.
/// * **surface … surfaceContainerHighest** are the brief's backgrounds in order
///   of elevation; **outlineVariant** is its border and **outline** its muted
///   grey, which is the one grey that holds 3:1 on both black and white.
abstract final class AppColorScheme {
  /// The primary theme.
  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: AppPalette.purple300,
    onPrimary: AppPalette.purple950,
    primaryContainer: AppPalette.purple500,
    onPrimaryContainer: AppPalette.neutral0,
    primaryFixed: AppPalette.purple100,
    primaryFixedDim: AppPalette.purple200,
    onPrimaryFixed: AppPalette.purple950,
    onPrimaryFixedVariant: AppPalette.purple700,
    secondary: AppPalette.purple200,
    onSecondary: AppPalette.purple950,
    secondaryContainer: AppPalette.purple900,
    onSecondaryContainer: AppPalette.purple100,
    secondaryFixed: AppPalette.purple100,
    secondaryFixedDim: AppPalette.purple200,
    onSecondaryFixed: AppPalette.purple950,
    onSecondaryFixedVariant: AppPalette.purple700,
    tertiary: AppPalette.pink300,
    onTertiary: AppPalette.pink950,
    tertiaryContainer: AppPalette.pink900,
    onTertiaryContainer: AppPalette.pink100,
    tertiaryFixed: AppPalette.pink100,
    tertiaryFixedDim: AppPalette.pink200,
    onTertiaryFixed: AppPalette.pink950,
    onTertiaryFixedVariant: AppPalette.pink700,
    error: AppPalette.error300,
    onError: AppPalette.error950,
    errorContainer: AppPalette.error900,
    onErrorContainer: AppPalette.error200,
    surface: AppPalette.neutral1000,
    onSurface: AppPalette.neutral0,
    onSurfaceVariant: AppPalette.neutral400,
    surfaceDim: AppPalette.neutral1000,
    surfaceBright: AppPalette.neutral750,
    surfaceContainerLowest: AppPalette.neutral1000,
    surfaceContainerLow: AppPalette.neutral950,
    surfaceContainer: AppPalette.neutral900,
    surfaceContainerHigh: AppPalette.neutral850,
    surfaceContainerHighest: AppPalette.neutral750,
    outline: AppPalette.neutral500,
    outlineVariant: AppPalette.neutral800,
    shadow: AppPalette.neutral1000,
    scrim: AppPalette.neutral1000,
    inverseSurface: AppPalette.neutral0,
    onInverseSurface: AppPalette.neutral1000,
    inversePrimary: AppPalette.purple500,
    surfaceTint: Color(0x00000000),
  );

  /// The light theme, derived from the same palette.
  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: AppPalette.purple500,
    onPrimary: AppPalette.neutral0,
    primaryContainer: AppPalette.purple500,
    onPrimaryContainer: AppPalette.neutral0,
    primaryFixed: AppPalette.purple100,
    primaryFixedDim: AppPalette.purple200,
    onPrimaryFixed: AppPalette.purple950,
    onPrimaryFixedVariant: AppPalette.purple700,
    secondary: AppPalette.purple700,
    onSecondary: AppPalette.neutral0,
    secondaryContainer: AppPalette.purple100,
    onSecondaryContainer: AppPalette.purple900,
    secondaryFixed: AppPalette.purple100,
    secondaryFixedDim: AppPalette.purple200,
    onSecondaryFixed: AppPalette.purple950,
    onSecondaryFixedVariant: AppPalette.purple700,
    tertiary: AppPalette.pink700,
    onTertiary: AppPalette.neutral0,
    tertiaryContainer: AppPalette.pink100,
    onTertiaryContainer: AppPalette.pink900,
    tertiaryFixed: AppPalette.pink100,
    tertiaryFixedDim: AppPalette.pink200,
    onTertiaryFixed: AppPalette.pink950,
    onTertiaryFixedVariant: AppPalette.pink700,
    error: AppPalette.error700,
    onError: AppPalette.neutral0,
    errorContainer: AppPalette.error100,
    onErrorContainer: AppPalette.error900,
    surface: AppPalette.neutral0,
    onSurface: AppPalette.neutral1000,
    onSurfaceVariant: AppPalette.neutral600,
    surfaceDim: AppPalette.neutral200,
    surfaceBright: AppPalette.neutral0,
    surfaceContainerLowest: AppPalette.neutral0,
    surfaceContainerLow: AppPalette.neutral50,
    surfaceContainer: AppPalette.neutral100,
    surfaceContainerHigh: AppPalette.neutral150,
    surfaceContainerHighest: AppPalette.neutral200,
    outline: AppPalette.neutral500,
    outlineVariant: AppPalette.neutral300,
    shadow: AppPalette.neutral1000,
    scrim: AppPalette.neutral1000,
    inverseSurface: AppPalette.neutral900,
    onInverseSurface: AppPalette.neutral0,
    inversePrimary: AppPalette.purple300,
    surfaceTint: Color(0x00000000),
  );
}
