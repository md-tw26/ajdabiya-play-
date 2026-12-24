// AjdabiyaPlay typefaces.

/// Cairo ships with the app (assets/fonts, six static weights, SIL OFL), so
/// Arabic and Latin text render with the same glyphs on every platform and
/// offline.
abstract final class AppTypography {
  /// The text family declared in pubspec.yaml.
  static const String fontFamily = 'Cairo';

  /// The wordmark family: Inter Black Italic, the closest free match to the
  /// logo's lettering. Used for the word "AjdabiyaPlay" and nothing else.
  static const String wordmarkFamily = 'Wordmark';
}
