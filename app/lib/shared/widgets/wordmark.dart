import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/app_typography.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/theme/widgets/brand_gradient.dart';

/// "AjdabiyaPlay" with "Play" in the brand gradient, set in the logo's
/// typeface (a heavy italic grotesque). Always left-to-right, like the logo.
///
/// The text half follows the theme (white on black, black on white); the
/// gradient half is the same in both.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.fontSize = 22, this.color});

  final double fontSize;

  /// Overrides the color of "Ajdabiya".
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = TextStyle(
      fontFamily: AppTypography.wordmarkFamily,
      fontSize: fontSize,
      height: 1.2,
      letterSpacing: -fontSize * 0.02,
      fontWeight: FontWeight.w900,
      fontStyle: FontStyle.italic,
      color: color ?? context.appColors.textPrimary,
    );
    return Semantics(
      label: 'AjdabiyaPlay',
      excludeSemantics: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Ajdabiya', style: style),
            GradientMask(
              gradient: AppGradients.wordmark,
              child: Text('Play', style: style),
            ),
          ],
        ),
      ),
    );
  }
}
