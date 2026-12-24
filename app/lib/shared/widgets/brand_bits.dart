import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';

/// On the story of someone whose match is on right now: a red dot and the
/// words, never the dot alone.
class PlayingPill extends StatelessWidget {
  const PlayingPill({super.key, this.ringColor});

  /// Outline in the color of the surface underneath, when it overlaps a ring.
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: ShapeDecoration(
        color: colors.surfaceHighest,
        shape: StadiumBorder(
          side: ringColor == null ? BorderSide.none : BorderSide(color: ringColor!, width: 2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(shape: BoxShape.circle, color: colors.live),
          ),
          const SizedBox(width: 6),
          Text(
            tr(context, 'يلعب الآن', 'PLAYING'),
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// A special badge on the warm half of the brand gradient, with black text:
/// trending, a new challenge, registration open.
class EnergyTag extends StatelessWidget {
  const EnergyTag({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(gradient: AppGradients.energy, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: AppGradients.onEnergy),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: AppGradients.onEnergy,
            ),
          ),
        ],
      ),
    );
  }
}

/// A star with the number it stands for. The star is decoration; the number
/// is what people read.
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.value, this.count});

  final String value;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.star_rounded, size: 18, color: colors.rating),
        const SizedBox(width: 2),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        if (count != null) Text(' ($count)', style: TextStyle(fontSize: 13, color: colors.textSecondary)),
      ],
    );
  }
}

/// Recent results as letters on status colors: win, draw, loss.
class FormDots extends StatelessWidget {
  const FormDots({super.key, required this.results, this.size = 22});

  /// One letter per match: `w`, `d` or `l`.
  final String results;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final String r in results.split(''))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (r) {
                  'w' => colors.success.solid,
                  'l' => colors.error.solid,
                  _ => colors.surfaceHighest,
                },
              ),
              child: Text(
                switch (r) {
                  'w' => tr(context, 'ف', 'W'),
                  'l' => tr(context, 'خ', 'L'),
                  _ => tr(context, 'ت', 'D'),
                },
                style: TextStyle(
                  fontSize: size * 0.5,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: switch (r) {
                    'w' => colors.success.onSolid,
                    'l' => colors.error.onSolid,
                    _ => colors.textSecondary,
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A rounded square holding an icon, colored by what it stands for.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.background, this.foreground, this.size = 44});

  final IconData icon;

  /// Defaults to `surfaceHighest`.
  final Color? background;

  /// Defaults to `textPrimary`.
  final Color? foreground;
  final double size;

  /// The quiet version of a status: its container with its text color.
  factory IconTile.status(StatusColors status, IconData icon, {double size = 44}) {
    return IconTile(icon: icon, background: status.container, foreground: status.onContainer, size: size);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? colors.surfaceHighest,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.5, color: foreground ?? colors.textPrimary),
    );
  }
}
