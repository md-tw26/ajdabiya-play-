import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/theme/widgets/brand_gradient.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';

@immutable
class BrandNavItem {
  const BrandNavItem({required this.icon, required this.activeIcon, required this.label, this.badge = 0});

  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// An unread counter on the icon; 0 hides it.
  final int badge;
}

/// The bottom bar. The active tab gets a filled icon painted with the brand
/// gradient and a short gradient bar on top; the rest stay secondary text.
class BrandNavBar extends StatelessWidget {
  const BrandNavBar({super.key, required this.items, required this.currentIndex, required this.onTap});

  final List<BrandNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: _NavButton(item: items[i], selected: i == currentIndex, onTap: () => onTap(i)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.badge,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.background, width: 1.5),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: TextStyle(fontSize: 10, height: 1.2, fontWeight: FontWeight.w800, color: colors.onBadge),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});

  final BrandNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    final Color color = selected ? colors.textPrimary : colors.textSecondary;
    final Widget icon = Icon(selected ? item.activeIcon : item.icon, size: 26, color: color);

    return UiPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: item.badge > 0 ? '${item.label}, ${item.badge}' : item.label,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool focused = states.contains(WidgetState.focused);
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    if (selected) GradientMask(child: icon) else icon,
                    if (item.badge > 0)
                      PositionedDirectional(top: -4, end: -10, child: _CountBadge(item.badge)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, height: 1.3, fontWeight: FontWeight.w600, color: color),
                ),
              ],
            ),
            if (selected)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: AppGradients.brand,
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                      ),
                    ),
                  ),
                ),
              ),
            if (focused)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(border: Border.all(color: context.ui.ring, width: 2)),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The same destinations as a side bar, for wide screens.
class BrandSideNav extends StatelessWidget {
  const BrandSideNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.header,
    this.footer,
    this.width = 248,
  });

  final List<BrandNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Widget? header;
  final Widget? footer;
  final double width;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: p.background,
        border: BorderDirectional(end: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (header != null) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 20), child: header),
              for (int i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _SideItem(item: items[i], selected: i == currentIndex, onTap: () => onTap(i)),
                ),
              const Spacer(),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({required this.item, required this.selected, required this.onTap});

  final BrandNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final Color ink = selected ? p.foreground : p.mutedForeground;
    final Widget icon = Icon(selected ? item.activeIcon : item.icon, size: 24, color: ink);
    return UiPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: item.label,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool hovered = states.contains(WidgetState.hovered);
        final bool focused = states.contains(WidgetState.focused);
        return AnimatedContainer(
          duration: UiMotion.fast,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected || hovered ? p.accent : UiPalette.transparent,
            borderRadius: UiRadius.rLg,
            boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
          ),
          child: Row(
            children: <Widget>[
              selected ? GradientMask(child: icon) : icon,
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tSubtitle.copyWith(
                    color: ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              if (item.badge > 0) _CountBadge(item.badge),
            ],
          ),
        );
      },
    );
  }
}
