import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui_button.dart';
import 'package:ajdabiya_play/core/ui/ui_input.dart';
import 'package:ajdabiya_play/core/ui/ui_overlays.dart';
import 'package:ajdabiya_play/core/ui/ui_pressable.dart';
import 'package:ajdabiya_play/core/ui/ui_tokens.dart';

/// shadcn's Checkbox: 20px, 5px corners, brand purple when checked.
class UiCheckbox extends StatelessWidget {
  const UiCheckbox({super.key, required this.value, required this.onChanged, this.label, this.errorText});

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Tapping the label toggles the box too.
  final Widget? label;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool hasError = errorText != null && errorText!.isNotEmpty;
    return Semantics(
      checked: value,
      child: UiPressable(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        isButton: false,
        builder: (BuildContext context, Set<WidgetState> states) {
          final bool focused = states.contains(WidgetState.focused);
          final Widget box = AnimatedContainer(
            duration: UiMotion.fast,
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: value ? p.primary : UiPalette.transparent,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: hasError ? p.destructive : (value ? p.primary : p.input)),
              boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
            ),
            child: value ? Icon(Icons.check_rounded, size: 15, color: p.primaryForeground) : null,
          );
          if (label == null) {
            return box;
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(padding: const EdgeInsets.only(top: 2), child: box),
              const SizedBox(width: 10),
              Expanded(child: label!),
            ],
          );
        },
      ),
    );
  }
}

/// shadcn's Switch: a 40×24 track, brand purple when on.
class UiSwitch extends StatelessWidget {
  const UiSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Semantics(
      toggled: value,
      child: UiPressable(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        isButton: false,
        builder: (BuildContext context, Set<WidgetState> states) {
          final bool focused = states.contains(WidgetState.focused);
          return AnimatedContainer(
            duration: UiMotion.base,
            curve: UiMotion.curve,
            width: 42,
            height: 24,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: value ? p.primary : p.input,
              borderRadius: BorderRadius.circular(12),
              boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
            ),
            child: AnimatedAlign(
              duration: UiMotion.base,
              curve: UiMotion.curve,
              alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFFFFF),
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A row of text with a [UiSwitch] at the end: a setting.
class UiSwitchTile extends StatelessWidget {
  const UiSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      isButton: false,
      builder: (BuildContext context, Set<WidgetState> states) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 22, color: p.mutedForeground),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: context.tLabel),
                    if (subtitle != null) Text(subtitle!, style: context.tMutedSm),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              UiSwitch(value: value, onChanged: onChanged),
            ],
          ),
        );
      },
    );
  }
}

/// shadcn's "radio card": a bordered row that lights up when chosen. One
/// widget for single choice (radio dot) and multiple choice (check).
class UiOptionCard extends StatelessWidget {
  const UiOptionCard({
    super.key,
    required this.selected,
    required this.onTap,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.multi = false,
  });

  final bool selected;
  final VoidCallback? onTap;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: !multi,
      child: UiPressable(
        onTap: onTap,
        isButton: false,
        builder: (BuildContext context, Set<WidgetState> states) {
          final bool focused = states.contains(WidgetState.focused);
          final bool hovered = states.contains(WidgetState.hovered);
          return AnimatedContainer(
            duration: UiMotion.fast,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected
                  ? p.primaryInk.withValues(alpha: 0.10)
                  : (hovered ? p.accent.withValues(alpha: 0.5) : p.card),
              borderRadius: UiRadius.rXl,
              border: Border.all(color: selected ? p.primaryInk : p.border, width: selected ? 1.5 : 1),
              boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
            ),
            child: Row(
              children: <Widget>[
                if (leading != null) ...<Widget>[leading!, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: context.tLabel),
                      if (subtitle != null) Text(subtitle!, style: context.tMutedSm),
                    ],
                  ),
                ),
                if (trailing != null) ...<Widget>[const SizedBox(width: 8), trailing!],
                const SizedBox(width: 10),
                _Indicator(selected: selected, multi: multi),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({required this.selected, required this.multi});

  final bool selected;
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return AnimatedContainer(
      duration: UiMotion.fast,
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: multi ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: multi ? BorderRadius.circular(5) : null,
        color: selected ? p.primary : UiPalette.transparent,
        border: Border.all(color: selected ? p.primary : p.input),
      ),
      child: selected
          ? Icon(multi ? Icons.check_rounded : Icons.circle, size: multi ? 15 : 8, color: p.primaryForeground)
          : null,
    );
  }
}

/// A pill that toggles: filters, positions, interests.
class UiChip extends StatelessWidget {
  const UiChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Semantics(
      selected: selected,
      child: UiPressable(
        onTap: onTap,
        isButton: true,
        builder: (BuildContext context, Set<WidgetState> states) {
          final bool focused = states.contains(WidgetState.focused);
          final bool hovered = states.contains(WidgetState.hovered);
          final Color ink = selected ? p.primaryInk : p.foreground;
          return AnimatedContainer(
            duration: UiMotion.fast,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: selected ? p.primaryInk.withValues(alpha: 0.14) : (hovered ? p.accent : p.muted),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? p.primaryInk : UiPalette.transparent),
              boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[Icon(icon, size: 16, color: ink), const SizedBox(width: 6)],
                Text(
                  label,
                  style: context.tLabel.copyWith(
                    color: ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                if (count != null) ...<Widget>[
                  const SizedBox(width: 6),
                  Text('$count', style: context.tSmall.copyWith(color: p.mutedForeground)),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A horizontally scrolling row of [UiChip]s, single choice.
class UiChipRow<T> extends StatelessWidget {
  const UiChipRow({
    super.key,
    required this.values,
    required this.labelOf,
    required this.selected,
    required this.onSelected,
    this.iconOf,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<T> values;
  final String Function(T value) labelOf;
  final T selected;
  final ValueChanged<T> onSelected;
  final IconData? Function(T value)? iconOf;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: values.length,
        separatorBuilder: (BuildContext context, int index) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final T value = values[index];
          return Center(
            child: UiChip(
              label: labelOf(value),
              icon: iconOf?.call(value),
              selected: value == selected,
              onTap: () => onSelected(value),
            ),
          );
        },
      ),
    );
  }
}

// --------------------------------------------------------------- Select ----

@immutable
class UiSelectOption<T> {
  const UiSelectOption({required this.value, required this.label, this.subtitle, this.icon});

  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
}

/// shadcn's Select. On a phone the list opens as a sheet.
class UiSelect<T> extends StatelessWidget {
  const UiSelect({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.label,
    this.hint,
    this.errorText,
    this.leadingIcon,
    this.sheetTitle,
    this.searchHint,
    this.enabled = true,
  });

  final List<UiSelectOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? label;
  final String? hint;
  final String? errorText;
  final IconData? leadingIcon;
  final String? sheetTitle;

  /// Adds a search box to the sheet (for long lists such as cities).
  final String? searchHint;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    UiSelectOption<T>? current;
    for (final UiSelectOption<T> o in options) {
      if (o.value == value) {
        current = o;
      }
    }
    final bool hasError = errorText != null && errorText!.isNotEmpty;

    return UiField(
      label: label,
      errorText: errorText,
      child: UiPressable(
        enabled: enabled,
        onTap: () async {
          final T? picked = await showUiSheet<T>(
            context,
            title: sheetTitle ?? label,
            scrollable: false,
            builder: (BuildContext ctx) =>
                _SelectList<T>(options: options, value: value, searchHint: searchHint),
          );
          if (picked != null) {
            onChanged(picked);
          }
        },
        builder: (BuildContext context, Set<WidgetState> states) {
          final bool focused = states.contains(WidgetState.focused);
          return AnimatedContainer(
            duration: UiMotion.fast,
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsetsDirectional.only(start: 12, end: 10),
            decoration: BoxDecoration(
              color: p.dark ? const Color(0x0AFFFFFF) : p.background,
              borderRadius: UiRadius.rLg,
              border: Border.all(color: hasError ? p.destructive : (focused ? p.ring : p.input)),
              boxShadow: focused ? p.focusRing() : p.shadowXs,
            ),
            child: Row(
              children: <Widget>[
                if (current?.icon != null || leadingIcon != null) ...<Widget>[
                  Icon(current?.icon ?? leadingIcon, size: 19, color: p.mutedForeground),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    current?.label ?? hint ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tBodyLg.copyWith(
                      fontSize: 15,
                      color: current == null ? p.mutedForeground.withValues(alpha: 0.75) : p.foreground,
                    ),
                  ),
                ),
                Icon(Icons.unfold_more_rounded, size: 19, color: p.mutedForeground),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SelectList<T> extends StatefulWidget {
  const _SelectList({required this.options, required this.value, this.searchHint});

  final List<UiSelectOption<T>> options;
  final T? value;
  final String? searchHint;

  @override
  State<_SelectList<T>> createState() => _SelectListState<T>();
}

class _SelectListState<T> extends State<_SelectList<T>> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final String q = _query.text.trim().toLowerCase();
    final List<UiSelectOption<T>> shown = q.isEmpty
        ? widget.options
        : widget.options.where((UiSelectOption<T> o) => o.label.toLowerCase().contains(q)).toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.searchHint != null) ...<Widget>[
          UiSearchField(
            controller: _query,
            hint: widget.searchHint,
            onChanged: (String _) => setState(() {}),
          ),
          const SizedBox(height: 8),
        ],
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: shown.length,
            itemBuilder: (BuildContext context, int index) {
              final UiSelectOption<T> o = shown[index];
              final bool chosen = o.value == widget.value;
              return UiPressable(
                onTap: () => Navigator.of(context).pop(o.value),
                isButton: true,
                selected: chosen,
                builder: (BuildContext context, Set<WidgetState> states) {
                  final bool active =
                      states.contains(WidgetState.pressed) || states.contains(WidgetState.hovered);
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: active ? p.accent.withValues(alpha: 0.6) : null,
                      borderRadius: UiRadius.rLg,
                    ),
                    child: Row(
                      children: <Widget>[
                        if (o.icon != null) ...<Widget>[
                          Icon(o.icon, size: 20, color: p.mutedForeground),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(o.label, style: context.tLabel),
                              if (o.subtitle != null) Text(o.subtitle!, style: context.tMutedSm),
                            ],
                          ),
                        ),
                        if (chosen) Icon(Icons.check_rounded, size: 20, color: p.primaryInk),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

/// − 3 + : a small counter.
class UiStepper extends StatelessWidget {
  const UiStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
    this.step = 1,
    this.format,
    this.decrementLabel = 'Decrease',
    this.incrementLabel = 'Increase',
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final int step;
  final String Function(int value)? format;
  final String decrementLabel;
  final String incrementLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        UiIconButton(
          icon: Icons.remove_rounded,
          tooltip: decrementLabel,
          variant: UiButtonVariant.outline,
          size: UiButtonSize.sm,
          onPressed: value - step >= min ? () => onChanged(value - step) : null,
        ),
        Container(
          constraints: const BoxConstraints(minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(format?.call(value) ?? '$value', textAlign: TextAlign.center, style: context.tSubtitle),
        ),
        UiIconButton(
          icon: Icons.add_rounded,
          tooltip: incrementLabel,
          variant: UiButtonVariant.outline,
          size: UiButtonSize.sm,
          onPressed: value + step <= max ? () => onChanged(value + step) : null,
        ),
      ],
    );
  }
}
