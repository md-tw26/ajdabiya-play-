// AjdabiyaPlay — the two themes: the color system plus the shadcn/ui shapes.
//
// Colors come from AppColors / AppColorScheme. Radii (10px base), borders,
// type scale and the flat, ripple-free interaction states follow shadcn/ui.
// The UI kit in core/ui draws its own widgets; this theme makes the Material
// widgets that remain (dialogs, pickers, sliders, app bars) match them.

import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'app_color_scheme.dart';
import 'app_colors.dart';
import 'app_typography.dart';
import 'material.dart';

/// `MaterialApp(theme: AppTheme.light, darkTheme: AppTheme.dark, themeMode: ThemeMode.dark)`
abstract final class AppTheme {
  /// The primary theme: black, white type, color used sparingly.
  static final ThemeData dark = _build(AppColorScheme.dark, AppColors.dark);

  /// The light theme.
  static final ThemeData light = _build(AppColorScheme.light, AppColors.light);

  static const Color _none = Color(0x00000000);

  /// The type scale: shadcn's text-xs … text-3xl, in Cairo.
  ///
  /// No letter spacing anywhere: it breaks the joining of Arabic letters.
  static TextTheme _textTheme(Color ink) {
    TextStyle s(double size, FontWeight weight, double height) =>
        TextStyle(fontSize: size, fontWeight: weight, height: height, letterSpacing: 0, color: ink);
    return TextTheme(
      displayLarge: s(40, FontWeight.w800, 1.15),
      displayMedium: s(34, FontWeight.w800, 1.18),
      displaySmall: s(30, FontWeight.w800, 1.2),
      headlineLarge: s(26, FontWeight.w800, 1.25),
      headlineMedium: s(22, FontWeight.w700, 1.3),
      headlineSmall: s(20, FontWeight.w700, 1.3),
      titleLarge: s(18, FontWeight.w700, 1.35),
      titleMedium: s(16, FontWeight.w600, 1.4),
      titleSmall: s(14, FontWeight.w600, 1.4),
      bodyLarge: s(16, FontWeight.w400, 1.5),
      bodyMedium: s(14, FontWeight.w400, 1.5),
      bodySmall: s(12, FontWeight.w400, 1.45),
      labelLarge: s(14, FontWeight.w600, 1.3),
      labelMedium: s(12, FontWeight.w600, 1.3),
      labelSmall: s(11, FontWeight.w600, 1.3),
    );
  }

  static ThemeData _build(ColorScheme scheme, AppColors colors) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final Color popover = isDark ? colors.surfaceElevated : colors.background;
    final Color accent = isDark ? colors.surfaceHighest : colors.surfaceElevated;
    final BorderRadius r10 = BorderRadius.circular(10);

    final ThemeData base = ThemeData(
      colorScheme: scheme,
      fontFamily: AppTypography.fontFamily,
      textTheme: _textTheme(colors.textPrimary),
      extensions: <ThemeExtension<dynamic>>[colors],
      scaffoldBackgroundColor: colors.background,
      iconTheme: IconThemeData(color: colors.textPrimary),
      dividerTheme: DividerThemeData(color: colors.border, thickness: 1, space: 1),

      // shadcn has no ripples: pressed and hover are flat tints.
      splashFactory: NoSplash.splashFactory,
      splashColor: _none,
      highlightColor: accent.withValues(alpha: 0.5),
      hoverColor: accent.withValues(alpha: 0.35),

      // Surfaces keep their flat tone: no elevation tint.
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: _none,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 18,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
        ),
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: isDark ? colors.surfaceCard : colors.background,
        surfaceTintColor: _none,
        shadowColor: _none,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: popover,
        surfaceTintColor: _none,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.borderStrong),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: popover,
        modalBackgroundColor: popover,
        surfaceTintColor: _none,
        dragHandleColor: colors.borderStrong,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: colors.borderStrong),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: popover,
        surfaceTintColor: _none,
        elevation: 6,
        shadowColor: const Color(0x66000000),
        shape: RoundedRectangleBorder(
          borderRadius: r10,
          side: BorderSide(color: colors.borderStrong),
        ),
        textStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          height: 1.4,
          fontWeight: FontWeight.w500,
          color: colors.textPrimary,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(color: colors.textPrimary, borderRadius: BorderRadius.circular(6)),
        textStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 12,
          height: 1.3,
          fontWeight: FontWeight.w500,
          color: colors.textInverse,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: popover,
        surfaceTintColor: _none,
        dividerColor: colors.borderStrong,
      ),
      timePickerTheme: TimePickerThemeData(backgroundColor: popover),
      drawerTheme: DrawerThemeData(backgroundColor: colors.backgroundSecondary, surfaceTintColor: _none),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.background,
        surfaceTintColor: _none,
        elevation: 0,
      ),

      // Buttons, strongest to quietest:
      //   UiButton gradient — the one primary action on a screen.
      //   FilledButton      — brand purple, white label.
      //   ElevatedButton    — the neutral (secondary) button.
      //   OutlinedButton    — outlined, white label.
      //   TextButton        — the readable purple ink.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          shape: RoundedRectangleBorder(borderRadius: r10),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: colors.textPrimary,
          surfaceTintColor: _none,
          shadowColor: _none,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: r10),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          side: BorderSide(color: colors.outline),
          shape: RoundedRectangleBorder(borderRadius: r10),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          shape: RoundedRectangleBorder(borderRadius: r10),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
      ),

      // Inputs that Material still draws (pickers, autocomplete): outlined,
      // 10px corners, a purple focus border.
      inputDecorationTheme: InputDecorationThemeData(
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        hintStyle: TextStyle(color: colors.textMuted),
        prefixIconColor: colors.textSecondary,
        suffixIconColor: colors.textSecondary,
        border: OutlineInputBorder(
          borderRadius: r10,
          borderSide: BorderSide(color: colors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: r10,
          borderSide: BorderSide(color: colors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: r10,
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: r10,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: r10,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withAlpha(0x4D),
        selectionHandleColor: scheme.primary,
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: colors.textPrimary,
        unselectedLabelColor: colors.textSecondary,
        indicatorColor: scheme.primary,
        dividerColor: colors.border,
      ),
      listTileTheme: ListTileThemeData(iconColor: colors.textSecondary, textColor: colors.textPrimary),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary, linearTrackColor: accent),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: accent,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.18),
        valueIndicatorColor: colors.textPrimary,
        valueIndicatorTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: colors.textInverse,
          fontWeight: FontWeight.w600,
        ),
      ),
      badgeTheme: BadgeThemeData(backgroundColor: colors.badge, textColor: colors.onBadge),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: popover,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        actionTextColor: scheme.primary,
        closeIconColor: colors.textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: r10,
          side: BorderSide(color: colors.borderStrong),
        ),
      ),
    );

    // The snack bar's text takes the theme's font, which exists only once the
    // theme is built.
    return base.copyWith(
      snackBarTheme: base.snackBarTheme.copyWith(
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(color: colors.textPrimary),
      ),
    );
  }
}
