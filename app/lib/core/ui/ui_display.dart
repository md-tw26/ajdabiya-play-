import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/app_palette.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui_pressable.dart';
import 'package:ajdabiya_play/core/ui/ui_tokens.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';

// ----------------------------------------------------------------- Card ----

/// shadcn's Card: 14px corners, a hairline border, and a soft shadow in the
/// light theme. Give it a [padding] for plain content, or none when it holds
/// full-bleed rows.
class UiCard extends StatelessWidget {
  const UiCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.radius = UiRadius.xl,
    this.color,
    this.borderColor,
    this.margin,
    this.clip = false,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final EdgeInsetsGeometry? margin;
  final bool clip;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Widget content = padding == null ? child : Padding(padding: padding!, child: child);
    final Color base = color ?? p.card;
    final BorderRadius r = BorderRadius.circular(radius);

    if (onTap == null) {
      return Container(
        margin: margin,
        clipBehavior: clip ? Clip.antiAlias : Clip.none,
        decoration: BoxDecoration(
          color: base,
          borderRadius: r,
          border: Border.all(color: borderColor ?? p.border),
          boxShadow: p.shadowSm,
        ),
        child: content,
      );
    }
    return UiPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool active = states.contains(WidgetState.pressed) || states.contains(WidgetState.hovered);
        final bool focused = states.contains(WidgetState.focused);
        return AnimatedContainer(
          duration: UiMotion.fast,
          margin: margin,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: active ? Color.alphaBlend(p.accent.withValues(alpha: 0.5), base) : base,
            borderRadius: r,
            border: Border.all(color: borderColor ?? p.border),
            boxShadow: focused ? p.focusRing() : p.shadowSm,
          ),
          child: content,
        );
      },
    );
  }
}

/// A card made of full-width rows, with hairlines between them.
class UiGroup extends StatelessWidget {
  const UiGroup({super.key, required this.children, this.margin});

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiCard(
      clip: true,
      margin: margin,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, thickness: 1, color: p.border),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// A list row: leading, a title with an optional subtitle, a trailing widget
/// or chevron.
class UiItem extends StatelessWidget {
  const UiItem({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.showChevron = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.titleMaxLines = 1,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  final bool showChevron;
  final EdgeInsetsGeometry padding;
  final int titleMaxLines;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      isButton: true,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool active = states.contains(WidgetState.pressed) || states.contains(WidgetState.hovered);
        return AnimatedContainer(
          duration: UiMotion.fast,
          padding: padding,
          color: active ? p.accent.withValues(alpha: 0.5) : UiPalette.transparent,
          child: Row(
            children: <Widget>[
              if (leading != null) ...<Widget>[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: titleMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: context.tLabel.copyWith(color: destructive ? p.destructive : p.foreground),
                    ),
                    if (subtitle != null)
                      Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tMutedSm),
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[const SizedBox(width: 8), trailing!],
              if (showChevron) ...<Widget>[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 22, color: p.mutedForeground),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// An icon on a soft rounded square: the leading of a settings row.
class UiIconBox extends StatelessWidget {
  const UiIconBox(this.icon, {super.key, this.size = 38, this.color, this.background});

  final IconData icon;
  final double size;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? p.muted,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(icon, size: size * 0.52, color: color ?? p.foreground),
    );
  }
}

/// A heading with an optional action on the opposite side.
class UiSectionHeader extends StatelessWidget {
  const UiSectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 10),
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: context.tTitle.copyWith(fontSize: 17)),
                if (subtitle != null) Text(subtitle!, style: context.tMutedSm),
              ],
            ),
          ),
          if (action != null && onAction != null)
            UiPressable(
              onTap: onAction,
              builder: (BuildContext context, Set<WidgetState> states) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Text(action!, style: context.tLabel.copyWith(color: p.primaryInk)),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Badge ----

enum UiBadgeVariant { primary, secondary, outline, destructive, success, warning, info, brand }

/// shadcn's Badge: a small label with 6px corners. Colored variants are the
/// quiet containers of the color system (readable text on a tinted ground);
/// [brand] is the warm gradient with black text, for special moments.
class UiBadge extends StatelessWidget {
  const UiBadge(
    this.label, {
    super.key,
    this.variant = UiBadgeVariant.secondary,
    this.icon,
    this.dense = false,
  });

  final String label;
  final UiBadgeVariant variant;
  final IconData? icon;

  /// 20px tall instead of 24.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    Color? fill;
    Gradient? gradient;
    Color ink = p.foreground;
    Border? border;
    switch (variant) {
      case UiBadgeVariant.primary:
        fill = p.primary;
        ink = p.primaryForeground;
      case UiBadgeVariant.secondary:
        fill = p.muted;
      case UiBadgeVariant.outline:
        border = Border.all(color: p.borderStrong);
      case UiBadgeVariant.destructive:
        fill = c.error.container;
        ink = c.error.onContainer;
      case UiBadgeVariant.success:
        fill = c.success.container;
        ink = c.success.onContainer;
      case UiBadgeVariant.warning:
        fill = c.warning.container;
        ink = c.warning.onContainer;
      case UiBadgeVariant.info:
        fill = c.info.container;
        ink = c.info.onContainer;
      case UiBadgeVariant.brand:
        gradient = AppGradients.energy;
        ink = AppGradients.onEnergy;
    }
    return Container(
      height: dense ? 20 : 24,
      padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 8),
      decoration: BoxDecoration(color: fill, gradient: gradient, border: border, borderRadius: UiRadius.rMd),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: dense ? 12 : 14, color: ink),
            SizedBox(width: dense ? 3 : 4),
          ],
          Text(
            label,
            maxLines: 1,
            style: TextStyle(fontSize: dense ? 11 : 12, height: 1.2, fontWeight: FontWeight.w700, color: ink),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- Avatar ----

const List<(Color, Color)> _avatarPairs = <(Color, Color)>[
  (AppPalette.purple700, AppPalette.magenta700),
  (AppPalette.magenta700, AppPalette.pink700),
  (AppPalette.pink700, AppPalette.orange700),
  (AppPalette.blue700, AppPalette.purple700),
  (AppPalette.orange700, AppPalette.red700),
  (AppPalette.info700, AppPalette.blue800),
  (AppPalette.success700, AppPalette.info700),
  (AppPalette.purple800, AppPalette.pink700),
];

/// The gradient an avatar, cover or crest takes for this [seed].
LinearGradient avatarGradientFor(String seed) {
  final (Color, Color) pair = _avatarPairs[stableHash(seed) % _avatarPairs.length];
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[pair.$1, pair.$2],
  );
}

/// shadcn's Avatar with its fallback: initials on a gradient chosen from the
/// name, so every person keeps one color everywhere. (A photo plugs in here
/// once uploads exist.)
class UiAvatar extends StatelessWidget {
  const UiAvatar({
    super.key,
    required this.name,
    this.photo,
    this.seed,
    this.size = 40,
    this.online = false,
    this.ringColor,
    this.square = false,
  });

  final String name;

  /// The address of a picture. The letters show until it is there.
  final String? photo;

  /// What picks the color; the name by default.
  final String? seed;
  final double size;
  final bool online;

  /// The ring around the presence dot: the surface the avatar sits on.
  final Color? ringColor;

  /// A rounded square instead of a circle (teams, venues).
  final bool square;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    final Widget letters = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: square ? BorderRadius.circular(size * 0.28) : null,
        gradient: avatarGradientFor(seed ?? name),
      ),
      child: Text(
        initialsOf(name),
        textDirection: isArabicText(name) ? TextDirection.rtl : TextDirection.ltr,
        style: TextStyle(
          fontSize: size * 0.4,
          height: 1.1,
          fontWeight: FontWeight.w700,
          color: AppPalette.white,
        ),
      ),
    );
    final String address = photo ?? '';
    final Widget face = address.isEmpty
        ? letters
        : ClipRRect(
            borderRadius: BorderRadius.circular(square ? size * 0.28 : size),
            child: Image.network(
              address,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
              gaplessPlayback: true,
              frameBuilder: (BuildContext context, Widget child, int? frame, bool wasLoaded) =>
                  wasLoaded || frame != null ? child : letters,
              errorBuilder: (BuildContext context, Object error, StackTrace? stack) => letters,
            ),
          );
    final Widget semantic = Semantics(label: name, image: true, excludeSemantics: true, child: face);
    if (!online) {
      return semantic;
    }
    final double dot = size * 0.3;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          semantic,
          PositionedDirectional(
            end: -size * 0.02,
            bottom: -size * 0.02,
            child: Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.online,
                border: Border.all(color: ringColor ?? c.background, width: size >= 56 ? 3 : 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Overlapping avatars with a "+N" at the end.
class UiAvatarGroup extends StatelessWidget {
  const UiAvatarGroup({
    super.key,
    required this.names,
    this.photos = const <String?>[],
    this.size = 28,
    this.max = 4,
    this.total,
  });

  final List<String> names;

  /// The picture of each name, in the same order; null for none.
  final List<String?> photos;
  final double size;
  final int max;

  /// The real number of people, when [names] is only a sample.
  final int? total;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final int shown = names.length < max ? names.length : max;
    final int extra = (total ?? names.length) - shown;
    final double step = size * 0.68;
    final int slots = shown + (extra > 0 ? 1 : 0);
    return SizedBox(
      width: slots == 0 ? 0 : size + step * (slots - 1),
      height: size,
      child: Stack(
        children: <Widget>[
          for (int i = 0; i < shown; i++)
            PositionedDirectional(
              start: i * step,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: p.card, width: 2),
                ),
                child: UiAvatar(name: names[i], photo: i < photos.length ? photos[i] : null, size: size - 4),
              ),
            ),
          if (extra > 0)
            PositionedDirectional(
              start: shown * step,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.muted,
                  border: Border.all(color: p.card, width: 2),
                ),
                child: Text(
                  '+$extra',
                  style: TextStyle(
                    fontSize: size * 0.34,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: p.foreground,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Separator ----

class UiSeparator extends StatelessWidget {
  const UiSeparator({super.key, this.label, this.margin = EdgeInsets.zero});

  /// Centered text on the line: "or".
  final String? label;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Widget line = Expanded(child: Divider(height: 1, thickness: 1, color: p.border));
    return Padding(
      padding: margin,
      child: label == null
          ? Divider(height: 1, thickness: 1, color: p.border)
          : Row(
              children: <Widget>[
                line,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(label!, style: context.tMutedSm),
                ),
                line,
              ],
            ),
    );
  }
}

// ------------------------------------------------------------- Skeleton ----

/// A pulsing placeholder for content that is loading.
class UiSkeleton extends StatefulWidget {
  const UiSkeleton({super.key, this.width, this.height = 14, this.radius = 6, this.circle = false});

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  State<UiSkeleton> createState() => _UiSkeletonState();
}

class _UiSkeletonState extends State<UiSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _anim,
        builder: (BuildContext context, Widget? child) {
          return Container(
            width: widget.circle ? widget.height : widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: widget.circle ? null : BorderRadius.circular(widget.radius),
              color: Color.lerp(p.muted, p.accent, _anim.value),
            ),
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------- Progress ----

class UiProgress extends StatelessWidget {
  const UiProgress({super.key, required this.value, this.height = 6, this.gradient = false, this.color});

  /// 0 to 1.
  final double value;
  final double height;

  /// Paint the fill with the brand gradient.
  final bool gradient;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Semantics(
      value: '${(value * 100).round()}%',
      child: Container(
        height: height,
        decoration: BoxDecoration(color: p.muted, borderRadius: BorderRadius.circular(height)),
        clipBehavior: Clip.antiAlias,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: value.clamp(0.0, 1.0)),
          duration: UiMotion.slow,
          curve: UiMotion.curve,
          builder: (BuildContext context, double v, Widget? child) {
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: v,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: gradient ? null : (color ?? p.primary),
                    gradient: gradient ? AppGradients.progress : null,
                    borderRadius: BorderRadius.circular(height),
                  ),
                  child: SizedBox(height: height),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Alert ----

enum UiAlertVariant { neutral, destructive, success, warning, info }

/// shadcn's Alert: an icon, a title, a description, optionally an action.
class UiAlert extends StatelessWidget {
  const UiAlert({
    super.key,
    required this.title,
    this.description,
    this.variant = UiAlertVariant.neutral,
    this.icon,
    this.action,
  });

  final String title;
  final String? description;
  final UiAlertVariant variant;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    final (Color, Color, Color, IconData) look = switch (variant) {
      UiAlertVariant.neutral => (p.card, p.border, p.foreground, Icons.info_outline_rounded),
      UiAlertVariant.destructive => (
        c.error.container,
        c.error.color.withValues(alpha: 0.5),
        c.error.onContainer,
        Icons.error_outline_rounded,
      ),
      UiAlertVariant.success => (
        c.success.container,
        c.success.color.withValues(alpha: 0.5),
        c.success.onContainer,
        Icons.check_circle_outline_rounded,
      ),
      UiAlertVariant.warning => (
        c.warning.container,
        c.warning.color.withValues(alpha: 0.5),
        c.warning.onContainer,
        Icons.warning_amber_rounded,
      ),
      UiAlertVariant.info => (
        c.info.container,
        c.info.color.withValues(alpha: 0.5),
        c.info.onContainer,
        Icons.info_outline_rounded,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: look.$1,
        borderRadius: UiRadius.rXl,
        border: Border.all(color: look.$2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon ?? look.$4, size: 20, color: look.$3),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: context.tLabel.copyWith(color: look.$3)),
                if (description != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    description!,
                    style: context.tSmall.copyWith(
                      color: variant == UiAlertVariant.neutral ? p.mutedForeground : look.$3,
                      fontSize: 13,
                    ),
                  ),
                ],
                if (action != null) ...<Widget>[const SizedBox(height: 8), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Empty ----

/// An empty list, a failed load, a search with no hits.
class UiEmpty extends StatelessWidget {
  const UiEmpty({super.key, required this.icon, required this.title, this.description, this.action});

  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: p.muted, borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, size: 26, color: p.mutedForeground),
              ),
              const SizedBox(height: 16),
              Text(title, style: context.tSubtitle, textAlign: TextAlign.center),
              if (description != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(description!, style: context.tMuted, textAlign: TextAlign.center),
              ],
              if (action != null) ...<Widget>[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- Tabs ----

@immutable
class UiTabItem {
  const UiTabItem({required this.label, this.icon, this.count});

  final String label;
  final IconData? icon;
  final int? count;
}

/// shadcn's Tabs: a grey track with the active trigger raised on it.
class UiTabs extends StatelessWidget {
  const UiTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
    this.scrollable = false,
    this.padding = EdgeInsets.zero,
  });

  final List<UiTabItem> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  /// Triggers keep their natural width and the track scrolls.
  final bool scrollable;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    Widget trigger(int i) => _TabTrigger(item: tabs[i], selected: i == index, onTap: () => onChanged(i));

    final Widget track = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: p.muted, borderRadius: BorderRadius.circular(UiRadius.lg + 2)),
      child: scrollable
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[for (int i = 0; i < tabs.length; i++) trigger(i)],
              ),
            )
          : Row(children: <Widget>[for (int i = 0; i < tabs.length; i++) Expanded(child: trigger(i))]),
    );
    return Padding(padding: padding, child: track);
  }
}

class _TabTrigger extends StatelessWidget {
  const _TabTrigger({required this.item, required this.selected, required this.onTap});

  final UiTabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      selected: selected,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool focused = states.contains(WidgetState.focused);
        final Color ink = selected ? p.foreground : p.mutedForeground;
        return AnimatedContainer(
          duration: UiMotion.base,
          curve: UiMotion.curve,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? p.background : UiPalette.transparent,
            borderRadius: BorderRadius.circular(UiRadius.md + 1),
            border: selected && p.dark ? Border.all(color: p.borderStrong) : null,
            boxShadow: focused ? p.focusRing() : (selected ? p.shadowSm : const <BoxShadow>[]),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (item.icon != null) ...<Widget>[
                Icon(item.icon, size: 16, color: ink),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tLabel.copyWith(
                    fontSize: 13,
                    color: ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              if (item.count != null && item.count! > 0) ...<Widget>[
                const SizedBox(width: 6),
                Text('${item.count}', style: context.tSmall.copyWith(color: p.mutedForeground)),
              ],
            ],
          ),
        );
      },
    );
  }
}

// --------------------------------------------------------------- Layout ----

/// Centers a phone-style column on wide screens.
class UiMaxWidth extends StatelessWidget {
  const UiMaxWidth({super.key, required this.child, this.maxWidth = UiLayout.column});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// The header of a screen: title, optional leading/actions, a hairline below.
class UiAppBar extends StatelessWidget implements PreferredSizeWidget {
  const UiAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
    this.border = true,
  });

  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;
  final bool border;

  @override
  Size get preferredSize => Size.fromHeight(56 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    // A back button brings its own space; without one the title needs a margin.
    final bool back =
        leading != null ||
        (automaticallyImplyLeading && (ModalRoute.of(context)?.impliesAppBarDismissal ?? false));
    return AppBar(
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      titleSpacing: back ? 0 : 16,
      title: titleWidget ?? (title == null ? null : Text(title!)),
      actions: <Widget>[...?actions, const SizedBox(width: 8)],
      bottom: bottom,
      shape: border ? Border(bottom: BorderSide(color: p.border)) : null,
    );
  }
}

/// A bar pinned to the bottom of a screen: a primary action and its summary.
class UiStickyBar extends StatelessWidget {
  const UiStickyBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        // As tall as what it holds: a Scaffold offers this place the whole
        // screen, and a plain centring widget would take it.
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: UiLayout.column),
            child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: child),
          ),
        ),
      ),
    );
  }
}
