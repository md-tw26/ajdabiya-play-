import 'package:ajdabiya_play/core/theme/material.dart';

/// The logo mark (the "A" and the ball) on its own black tile.
///
/// The artwork has a black ground, so it sits on a tile that stays black in
/// both themes, like an app icon, instead of floating on a white page.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72, this.borderColor});

  final double size;

  /// A hairline around the tile; on a black page it is what shows the tile.
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'AjdabiyaPlay',
      image: true,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.08),
        decoration: BoxDecoration(
          color: const Color(0xFF000000),
          borderRadius: BorderRadius.circular(size * 0.28),
          border: borderColor == null ? null : Border.all(color: borderColor!, width: 1),
        ),
        child: Image.asset(
          'assets/images/logo_mark.webp',
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
