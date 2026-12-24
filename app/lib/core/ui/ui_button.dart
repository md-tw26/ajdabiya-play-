import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui_pressable.dart';
import 'package:ajdabiya_play/core/ui/ui_tokens.dart';

/// shadcn's button variants.
///
/// * [primary]     — brand purple, white label.
/// * [gradient]    — the brand gradient: the one main action on a screen.
/// * [secondary]   — a quiet grey fill.
/// * [outline]     — a 1px border, no fill.
/// * [ghost]       — no border, no fill; tints on hover.
/// * [destructive] — red, for deleting and leaving.
/// * [link]        — text only, purple.
enum UiButtonVariant { primary, gradient, secondary, outline, ghost, destructive, link }

enum UiButtonSize { sm, md, lg }

class _Metrics {
  const _Metrics(this.height, this.pad, this.font, this.icon, this.radius);

  final double height;
  final double pad;
  final double font;
  final double icon;
  final double radius;
}

_Metrics _metricsOf(UiButtonSize size) {
  switch (size) {
    case UiButtonSize.sm:
      return const _Metrics(36, 12, 13, 16, 8);
    case UiButtonSize.md:
      return const _Metrics(44, 16, 14, 18, 10);
    case UiButtonSize.lg:
      return const _Metrics(52, 24, 16, 20, 12);
  }
}

/// A text button, with an optional leading and trailing icon and a loading state.
class UiButton extends StatelessWidget {
  const UiButton({
    super.key,
    this.label,
    this.child,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = UiButtonVariant.primary,
    this.size = UiButtonSize.md,
    this.loading = false,
    this.expand = false,
    this.semanticLabel,
  }) : assert(label != null || child != null, 'Give a label or a child.');

  final String? label;

  /// Replaces [label] when the content is more than one line of text.
  final Widget? child;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final UiButtonVariant variant;
  final UiButtonSize size;

  /// Shows a spinner and ignores taps.
  final bool loading;

  /// Fills the width it is given.
  final bool expand;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final _Metrics m = _metricsOf(size);
    final bool interactive = onPressed != null && !loading;
    final bool isLink = variant == UiButtonVariant.link;

    return UiPressable(
      enabled: interactive,
      onTap: interactive ? onPressed : null,
      semanticLabel: semanticLabel ?? label,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool hovered = states.contains(WidgetState.hovered);
        final bool pressed = states.contains(WidgetState.pressed);
        final bool focused = states.contains(WidgetState.focused);
        final bool disabled = states.contains(WidgetState.disabled);

        Color? fill;
        Gradient? gradient;
        Color foreground = p.foreground;
        Border? border;
        Color overlay = UiPalette.transparent;
        final Color tint = pressed || hovered ? p.accent : UiPalette.transparent;

        switch (variant) {
          case UiButtonVariant.primary:
            fill = p.primary;
            foreground = p.primaryForeground;
            overlay = _fillOverlay(pressed, hovered);
          case UiButtonVariant.gradient:
            gradient = AppGradients.action;
            foreground = AppGradients.onAction;
            overlay = _fillOverlay(pressed, hovered);
          case UiButtonVariant.destructive:
            fill = p.destructiveFill;
            foreground = p.onDestructiveFill;
            overlay = _fillOverlay(pressed, hovered);
          case UiButtonVariant.secondary:
            fill = pressed || hovered ? p.accent : p.muted;
          case UiButtonVariant.outline:
            fill = tint == UiPalette.transparent ? (p.dark ? UiPalette.transparent : p.background) : tint;
            border = Border.all(color: p.input);
          case UiButtonVariant.ghost:
            fill = tint;
          case UiButtonVariant.link:
            foreground = p.primaryInk;
        }

        final TextStyle textStyle = TextStyle(
          fontSize: m.font,
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: foreground,
          decoration: isLink && (hovered || pressed) ? TextDecoration.underline : TextDecoration.none,
          decorationColor: foreground,
        );

        final Widget content = Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (loading) ...<Widget>[
              SizedBox(
                width: m.icon - 2,
                height: m.icon - 2,
                child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
              ),
              const SizedBox(width: 8),
            ] else if (icon != null) ...<Widget>[
              Icon(icon, size: m.icon, color: foreground),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: child ?? Text(label!, maxLines: 1, overflow: TextOverflow.ellipsis, style: textStyle),
            ),
            if (trailingIcon != null) ...<Widget>[
              const SizedBox(width: 8),
              Icon(trailingIcon, size: m.icon, color: foreground),
            ],
          ],
        );

        final Widget body = isLink
            ? DefaultTextStyle.merge(style: textStyle, child: content)
            : AnimatedContainer(
                duration: UiMotion.fast,
                curve: UiMotion.curve,
                constraints: BoxConstraints(minHeight: m.height),
                padding: EdgeInsets.symmetric(horizontal: m.pad),
                decoration: BoxDecoration(
                  color: focused && gradient == null ? p.solid(fill ?? UiPalette.transparent) : fill,
                  gradient: gradient,
                  border: border,
                  borderRadius: BorderRadius.circular(m.radius),
                  boxShadow: focused
                      ? p.focusRing()
                      : (variant == UiButtonVariant.outline ? p.shadowXs : const <BoxShadow>[]),
                ),
                foregroundDecoration: BoxDecoration(
                  color: overlay,
                  borderRadius: BorderRadius.circular(m.radius),
                ),
                // The factors keep the button as big as its label. `alignment`
                // on the box would stretch it to all the space on offer.
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: DefaultTextStyle.merge(style: textStyle, child: content),
                ),
              );

        final Widget sized = expand ? SizedBox(width: double.infinity, child: body) : body;
        return Opacity(opacity: disabled && !loading ? 0.5 : 1, child: sized);
      },
    );
  }
}

Color _fillOverlay(bool pressed, bool hovered) {
  if (pressed) {
    return const Color(0x24000000);
  }
  if (hovered) {
    return const Color(0x14FFFFFF);
  }
  return UiPalette.transparent;
}

/// An icon-only button. [tooltip] is required: it is the accessible name.
class UiIconButton extends StatelessWidget {
  const UiIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.variant = UiButtonVariant.ghost,
    this.size = UiButtonSize.md,
    this.iconColor,
    this.badgeCount,
    this.showDot = false,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final UiButtonVariant variant;
  final UiButtonSize size;
  final Color? iconColor;

  /// An unread counter on the corner; 0 or null hides it.
  final int? badgeCount;

  /// A plain dot instead of a counter.
  final bool showDot;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final double box = switch (size) {
      UiButtonSize.sm => 36,
      UiButtonSize.md => 42,
      UiButtonSize.lg => 50,
    };
    final double glyph = switch (size) {
      UiButtonSize.sm => 18,
      UiButtonSize.md => 22,
      UiButtonSize.lg => 24,
    };

    return Tooltip(
      message: tooltip,
      child: UiPressable(
        onTap: onPressed,
        semanticLabel: tooltip,
        selected: selected,
        builder: (BuildContext context, Set<WidgetState> states) {
          final bool pressed = states.contains(WidgetState.pressed);
          final bool hovered = states.contains(WidgetState.hovered);
          final bool focused = states.contains(WidgetState.focused);
          Color fill = UiPalette.transparent;
          Color ink = iconColor ?? p.foreground;
          Gradient? gradient;
          Border? border;
          switch (variant) {
            case UiButtonVariant.primary:
              fill = p.primary;
              ink = p.primaryForeground;
            case UiButtonVariant.gradient:
              gradient = AppGradients.action;
              ink = AppGradients.onAction;
            case UiButtonVariant.destructive:
              fill = p.destructiveFill;
              ink = p.onDestructiveFill;
            case UiButtonVariant.secondary:
              fill = pressed || hovered ? p.accent : p.muted;
            case UiButtonVariant.outline:
              fill = pressed || hovered ? p.accent : UiPalette.transparent;
              border = Border.all(color: p.input);
            case UiButtonVariant.ghost || UiButtonVariant.link:
              fill = pressed || hovered ? p.accent : UiPalette.transparent;
          }
          final bool hasBadge = (badgeCount ?? 0) > 0 || showDot;
          final Widget glyphWidget = Icon(icon, size: glyph, color: ink);
          return Opacity(
            opacity: onPressed == null ? 0.5 : 1,
            child: AnimatedContainer(
              duration: UiMotion.fast,
              width: box,
              height: box,
              decoration: BoxDecoration(
                color: focused && gradient == null ? p.solid(fill) : fill,
                gradient: gradient,
                border: border,
                borderRadius: BorderRadius.circular(UiRadius.lg),
                boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: <Widget>[
                  glyphWidget,
                  if (hasBadge)
                    PositionedDirectional(
                      top: 5,
                      end: 5,
                      child: _CornerBadge(count: badgeCount ?? 0, ring: p.background),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CornerBadge extends StatelessWidget {
  const _CornerBadge({required this.count, required this.ring});

  final int count;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    final bool dot = count <= 0;
    final String text = count > 99 ? '99+' : '$count';
    return Container(
      constraints: BoxConstraints(minWidth: dot ? 10 : 18, minHeight: dot ? 10 : 18),
      padding: EdgeInsets.symmetric(horizontal: dot ? 0 : 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.badge,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: ring, width: 2),
      ),
      child: dot
          ? null
          : Text(
              text,
              style: TextStyle(fontSize: 10, height: 1.1, fontWeight: FontWeight.w700, color: colors.onBadge),
            ),
    );
  }
}
