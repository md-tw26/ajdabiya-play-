// AjdabiyaPlay color system — the three places the gradient is drawn.

import '../app_colors.dart';
import '../app_gradients.dart';
import '../material.dart';

/// Paints [child] with a gradient instead of a flat color: the active
/// navigation icon, the "Play" half of the wordmark, a headline number.
///
/// Keep it to icons and display type of 24px and up, on the main background.
/// The purple end of the gradient is only 3.2:1 on black, so it cannot carry
/// small text.
class GradientMask extends StatelessWidget {
  const GradientMask({super.key, required this.child, this.gradient = AppGradients.brand});

  final Widget child;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    final TextDirection direction = Directionality.of(context);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (Rect bounds) => gradient.createShader(bounds, textDirection: direction),
      child: child,
    );
  }
}

/// The story ring around an avatar.
///
/// Unseen stories get the signature gradient, seen ones a quiet grey ring,
/// and a live broadcast the warm half of the gradient.
class StoryRing extends StatelessWidget {
  const StoryRing({
    super.key,
    required this.child,
    this.seen = false,
    this.live = false,
    this.size = 68,
    this.strokeWidth = 2.5,
    this.gap = 3,
  });

  /// The avatar. It is clipped to a circle.
  final Widget child;

  /// Whether the viewer has already watched every story in the ring.
  final bool seen;

  /// Whether this person is broadcasting right now.
  final bool live;

  /// Outer diameter, ring included.
  final double size;
  final double strokeWidth;

  /// Space between the ring and the avatar, painted in the background color.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    final Gradient? gradient = seen ? null : (live ? AppGradients.energy : AppGradients.brand);

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(strokeWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: gradient,
        color: seen ? colors.borderStrong : null,
      ),
      child: Container(
        padding: EdgeInsets.all(gap),
        decoration: BoxDecoration(shape: BoxShape.circle, color: colors.background),
        child: ClipOval(child: child),
      ),
    );
  }
}

/// The primary call to action: one per screen.
///
/// Filled with [AppGradients.action], the part of the brand gradient on which
/// white text passes AA at every point. Pass [AppGradients.energy] together
/// with [AppGradients.onEnergy] for a warm variant with black text.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.gradient = AppGradients.action,
    this.foregroundColor = AppGradients.onAction,
    this.height = 52,
    this.borderRadius,
  });

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Usually a [Text], or a [Row] with an icon.
  final Widget child;
  final Gradient gradient;
  final Color foregroundColor;
  final double height;

  /// Defaults to a pill.
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    final bool enabled = onPressed != null;
    final Color foreground = enabled ? foregroundColor : colors.textMuted;

    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: enabled ? const Color(0x00000000) : colors.surfaceHighest,
        borderRadius: borderRadius ?? BorderRadius.circular(height / 2),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: enabled ? BoxDecoration(gradient: gradient) : null,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height, minWidth: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Center(
                  // Shrink to the label inside the minimum size, so the
                  // button keeps its height in bars and bottom slots.
                  widthFactor: 1,
                  heightFactor: 1,
                  child: IconTheme.merge(
                    data: IconThemeData(color: foreground),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: foreground, fontSize: 16, fontWeight: FontWeight.w700),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
