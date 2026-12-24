import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';

/// A link inside a sentence: purple, underlined on hover and focus.
class InlineLink extends StatelessWidget {
  const InlineLink({super.key, required this.label, required this.onTap, this.style});

  final String label;
  final VoidCallback? onTap;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool underline =
            states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed) ||
            states.contains(WidgetState.focused);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            label,
            style: (style ?? context.tBody).copyWith(
              color: p.primaryInk,
              fontWeight: FontWeight.w600,
              decoration: underline ? TextDecoration.underline : TextDecoration.none,
              decorationColor: p.primaryInk,
            ),
          ),
        );
      },
    );
  }
}
