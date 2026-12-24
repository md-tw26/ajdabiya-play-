import 'package:ajdabiya_play/core/theme/material.dart';

/// The interaction layer under every tappable kit widget: hover, pressed and
/// keyboard-focus states, Enter/Space activation, a pointer cursor and
/// semantics. shadcn has no ripple — the child tints itself from [states].
class UiPressable extends StatefulWidget {
  const UiPressable({
    super.key,
    required this.builder,
    this.onTap,
    this.onLongPress,
    this.onDoubleTap,
    this.enabled = true,
    this.semanticLabel,
    this.selected,
    this.isButton = true,
    this.focusNode,
    this.autofocus = false,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget Function(BuildContext context, Set<WidgetState> states) builder;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDoubleTap;
  final bool enabled;
  final String? semanticLabel;
  final bool? selected;
  final bool isButton;
  final FocusNode? focusNode;
  final bool autofocus;
  final HitTestBehavior behavior;

  @override
  State<UiPressable> createState() => _UiPressableState();
}

class _UiPressableState extends State<UiPressable> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null || widget.onDoubleTap != null);

  void _set(void Function() change) {
    if (mounted) {
      setState(change);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = _enabled;
    final Set<WidgetState> states = <WidgetState>{
      if (!enabled) WidgetState.disabled,
      if (enabled && _hovered) WidgetState.hovered,
      if (enabled && _pressed) WidgetState.pressed,
      if (enabled && _focused) WidgetState.focused,
      if (widget.selected ?? false) WidgetState.selected,
    };

    Widget child = widget.builder(context, states);
    if (enabled) {
      child = GestureDetector(
        behavior: widget.behavior,
        onTapDown: (TapDownDetails _) => _set(() => _pressed = true),
        onTapUp: (TapUpDetails _) => _set(() => _pressed = false),
        onTapCancel: () => _set(() => _pressed = false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onDoubleTap: widget.onDoubleTap,
        child: child,
      );
    }

    return Semantics(
      button: widget.isButton,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: enabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowHoverHighlight: (bool value) => _set(() => _hovered = value),
        onShowFocusHighlight: (bool value) => _set(() => _focused = value),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent intent) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: child,
      ),
    );
  }
}
