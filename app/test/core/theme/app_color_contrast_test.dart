// AjdabiyaPlay color system — contrast guard.
//
// Checks the real theme objects, in both themes, against the WCAG 2 floors
// the system promises: 7:1 for body text, 4.5:1 for every other text and
// label, 3:1 for icons, dots and control borders. If a palette value changes
// and a pairing drops below its floor, the failing test names the pair.

import 'package:ajdabiya_play/core/theme/app_color_scheme.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// The lowest contrast of [ink] against any point of [gradient].
double worstOnGradient(Color ink, LinearGradient gradient) {
  final List<Color> colors = gradient.colors;
  final List<double> stops =
      gradient.stops ?? <double>[for (int i = 0; i < colors.length; i++) i / (colors.length - 1)];
  double worst = double.infinity;
  for (int step = 0; step <= 400; step++) {
    final double t = step / 400;
    int segment = 0;
    while (segment < stops.length - 2 && t > stops[segment + 1]) {
      segment++;
    }
    final double span = stops[segment + 1] - stops[segment];
    final double local = span == 0 ? 0 : (t - stops[segment]) / span;
    final Color at = Color.lerp(colors[segment], colors[segment + 1], local)!;
    final double ratio = contrast(ink, at);
    if (ratio < worst) {
      worst = ratio;
    }
  }
  return worst;
}

void expectContrast(String name, Color foreground, Color background, double floor) {
  test('$name holds $floor:1', () {
    expect(contrast(foreground, background), greaterThanOrEqualTo(floor), reason: name);
  });
}

void checkTheme(String theme, ColorScheme scheme, AppColors colors) {
  group(theme, () {
    final Map<String, Color> surfaces = <String, Color>{
      'background': colors.background,
      'backgroundSecondary': colors.backgroundSecondary,
      'surfaceCard': colors.surfaceCard,
      'surfaceElevated': colors.surfaceElevated,
      'surfaceHighest': colors.surfaceHighest,
    };
    final Map<String, Color> inks = <String, Color>{
      'primary': scheme.primary,
      'secondary': scheme.secondary,
      'tertiary': scheme.tertiary,
      'error': scheme.error,
      'link': colors.link,
      'energy': colors.energy,
      'success': colors.success.color,
      'warning': colors.warning.color,
      'info': colors.info.color,
    };
    final Map<String, Color> graphics = <String, Color>{
      'textMuted': colors.textMuted,
      'outline': colors.outline,
      'like': colors.like,
      'live': colors.live,
      'online': colors.online,
    };

    surfaces.forEach((String surfaceName, Color surface) {
      expectContrast('textPrimary on $surfaceName', colors.textPrimary, surface, 7);
      expectContrast('textSecondary on $surfaceName', colors.textSecondary, surface, 4.5);
      inks.forEach((String inkName, Color ink) {
        expectContrast('$inkName on $surfaceName', ink, surface, 4.5);
      });
      // Muted text, outlines and graphic accents are promised on the four
      // surfaces of the brief, not on the pressed/inset fill.
      <String, Color>{
        'chart1': colors.chart1,
        'chart2': colors.chart2,
        'chart3': colors.chart3,
        'chart4': colors.chart4,
      }.forEach((String chartName, Color mark) {
        expectContrast('$chartName on $surfaceName', mark, surface, 3);
      });
      if (surfaceName != 'surfaceHighest') {
        graphics.forEach((String graphicName, Color graphic) {
          expectContrast('$graphicName on $surfaceName', graphic, surface, 3);
        });
      }
    });

    expectContrast('onPrimary on primary', scheme.onPrimary, scheme.primary, 4.5);
    expectContrast(
      'onPrimaryContainer on primaryContainer',
      scheme.onPrimaryContainer,
      scheme.primaryContainer,
      4.5,
    );
    expectContrast('onSecondary on secondary', scheme.onSecondary, scheme.secondary, 4.5);
    expectContrast(
      'onSecondaryContainer on secondaryContainer',
      scheme.onSecondaryContainer,
      scheme.secondaryContainer,
      4.5,
    );
    expectContrast('onTertiary on tertiary', scheme.onTertiary, scheme.tertiary, 4.5);
    expectContrast(
      'onTertiaryContainer on tertiaryContainer',
      scheme.onTertiaryContainer,
      scheme.tertiaryContainer,
      4.5,
    );
    expectContrast('onError on error', scheme.onError, scheme.error, 4.5);
    expectContrast('onErrorContainer on errorContainer', scheme.onErrorContainer, scheme.errorContainer, 4.5);
    expectContrast('onBadge on badge', colors.onBadge, colors.badge, 4.5);
    expectContrast('onVerified on verified', colors.onVerified, colors.verified, 3);

    <String, StatusColors>{
      'success': colors.success,
      'warning': colors.warning,
      'error': colors.error,
      'info': colors.info,
    }.forEach((String name, StatusColors status) {
      expectContrast('$name: onColor on color', status.onColor, status.color, 4.5);
      expectContrast('$name: onSolid on solid', status.onSolid, status.solid, 4.5);
      expectContrast('$name: onContainer on container', status.onContainer, status.container, 4.5);
      expectContrast('$name: color on container', status.color, status.container, 4.5);
    });
  });
}

void main() {
  checkTheme('dark', AppColorScheme.dark, AppColors.dark);
  checkTheme('light', AppColorScheme.light, AppColors.light);

  group('gradients', () {
    test('white text passes AA at every point of the action gradient', () {
      expect(worstOnGradient(AppGradients.onAction, AppGradients.action), greaterThanOrEqualTo(4.5));
    });
    test('black text passes AA at every point of the energy gradient', () {
      expect(worstOnGradient(AppGradients.onEnergy, AppGradients.energy), greaterThanOrEqualTo(4.5));
    });
    test('no single ink passes AA across the full brand gradient', () {
      // This is why the brand gradient never carries small text.
      expect(worstOnGradient(const Color(0xFFFFFFFF), AppGradients.brand) < 4.5, true);
      expect(worstOnGradient(const Color(0xFF000000), AppGradients.brand) < 4.5, true);
    });
  });
}
