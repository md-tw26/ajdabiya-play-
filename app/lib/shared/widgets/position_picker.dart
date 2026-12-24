import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';

/// The four positions as a 2×2 grid of choices: GK, DEF, MID, FWD with their
/// names. Used when signing up and when editing the profile.
class PositionPicker extends StatelessWidget {
  const PositionPicker({super.key, required this.value, required this.onChanged});

  final PlayPosition value;
  final ValueChanged<PlayPosition> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = (box.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (final PlayPosition p in PlayPosition.values)
              SizedBox(
                width: w,
                child: _PositionTile(position: p, selected: value == p, onTap: () => onChanged(p)),
              ),
          ],
        );
      },
    );
  }
}

class _PositionTile extends StatelessWidget {
  const _PositionTile({required this.position, required this.selected, required this.onTap});

  final PlayPosition position;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: context.bi(position.label),
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool focused = states.contains(WidgetState.focused);
        final bool hovered = states.contains(WidgetState.hovered);
        return AnimatedContainer(
          duration: UiMotion.base,
          curve: UiMotion.curve,
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected
                ? p.primaryInk.withValues(alpha: p.dark ? 0.16 : 0.08)
                : (hovered ? p.accent : UiPalette.transparent),
            borderRadius: UiRadius.rLg,
            border: Border.all(color: selected ? p.primaryInk : p.input, width: selected ? 1.5 : 1),
            boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 40,
                child: Text(
                  position.code,
                  style: context.tLabel.copyWith(
                    color: selected ? p.primaryInk : p.mutedForeground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  context.bi(position.label),
                  style: context.tLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
