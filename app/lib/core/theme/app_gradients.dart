// AjdabiyaPlay color system.
// Values mirror the AjdabiyaPlay design system; change them in both places together.

import 'package:flutter/painting.dart';

/// The brand gradients.
///
/// The gradient is an identity element, like the logo: it always runs from
/// yellow at the bottom-left to purple at the top-right and is **not** mirrored
/// in right-to-left layouts. Only [progress] follows the reading direction.
///
/// Ink rule — the signature gradient splits at two thirds. Black text passes
/// AA on the first two thirds, white text on the last third, and neither
/// passes across the whole run. So never set small text on [brand] itself:
/// use [action] (white ink) or [energy] (black ink), which are crops of it.
abstract final class AppGradients {
  /// The signature gradient. Story rings, the active navigation indicator,
  /// the wordmark, selected states. Decoration only — no small text on it.
  static const LinearGradient brand = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: <Color>[
      Color(0xFFFCAF45),
      Color(0xFFF77737),
      Color(0xFFFD1D1D),
      Color(0xFFE1306C),
      Color(0xFFC13584),
      Color(0xFF833AB4),
    ],
  );

  /// The last third of [brand]. White text holds at least 4.6:1 at every
  /// point, so this is the fill for the one primary call to action on a screen.
  static const LinearGradient action = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: <Color>[Color(0xFFD63274), Color(0xFFC13584), Color(0xFF833AB4)],
    stops: <double>[0.0, 0.4, 1.0],
  );

  /// The first 60% of [brand]. Black text holds at least 4.8:1 at every
  /// point. Special badges: MVP, trending, a new challenge.
  static const LinearGradient energy = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: <Color>[Color(0xFFFCAF45), Color(0xFFF77737), Color(0xFFFD1D1D), Color(0xFFE1306C)],
  );

  /// [brand] laid along the reading direction, for progress bars and story
  /// progress segments. Starts at the leading edge in both LTR and RTL.
  static const LinearGradient progress = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: <Color>[
      Color(0xFFFCAF45),
      Color(0xFFF77737),
      Color(0xFFFD1D1D),
      Color(0xFFE1306C),
      Color(0xFFC13584),
      Color(0xFF833AB4),
    ],
  );

  /// "Play" in the wordmark: the brand colors from left to right, as in the
  /// logo. The wordmark is always left-to-right, so this is never mirrored.
  static const LinearGradient wordmark = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[
      Color(0xFFFCAF45),
      Color(0xFFF77737),
      Color(0xFFFD1D1D),
      Color(0xFFE1306C),
      Color(0xFFC13584),
      Color(0xFF833AB4),
    ],
  );

  /// Protects white text set over the bottom of a photo or video.
  static const LinearGradient scrimBottom = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0x00000000), Color(0xCC000000)],
  );

  /// Protects the status bar and story header over the top of a photo.
  static const LinearGradient scrimTop = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0x99000000), Color(0x00000000)],
  );

  /// Text and icon color on [action].
  static const Color onAction = Color(0xFFFFFFFF);

  /// Text and icon color on [energy].
  static const Color onEnergy = Color(0xFF000000);
}
