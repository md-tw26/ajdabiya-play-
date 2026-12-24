import 'package:ajdabiya_play/core/theme/app_palette.dart';
import 'package:ajdabiya_play/core/theme/material.dart';

/// A team crest: a shield in the team's color with its initial.
///
/// Team colors are the team's own data. They stay inside the crest and never
/// color text or buttons.
class TeamCrest extends StatelessWidget {
  const TeamCrest({super.key, required this.initial, required this.color, this.photo, this.size = 44});

  final String initial;
  final Color color;

  /// The team's own badge; it is cut to the same shield.
  final String? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Widget plain = Container(
      width: size,
      height: size * 1.12,
      color: color,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.4,
          height: 1.2,
          fontWeight: FontWeight.w800,
          color: AppPalette.white,
        ),
      ),
    );
    final String address = photo ?? '';
    return ClipPath(
      clipper: const _ShieldClipper(),
      child: address.isEmpty
          ? plain
          : Image.network(
              address,
              width: size,
              height: size * 1.12,
              fit: BoxFit.cover,
              cacheWidth: (size * 1.2 * MediaQuery.devicePixelRatioOf(context)).round(),
              gaplessPlayback: true,
              frameBuilder: (BuildContext context, Widget child, int? frame, bool wasLoaded) =>
                  wasLoaded || frame != null ? child : plain,
              errorBuilder: (BuildContext context, Object error, StackTrace? stack) => plain,
            ),
    );
  }
}

class _ShieldClipper extends CustomClipper<Path> {
  const _ShieldClipper();

  @override
  Path getClip(Size size) {
    final double w = size.width;
    final double h = size.height;
    return Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w, h * 0.14)
      ..lineTo(w, h * 0.62)
      ..lineTo(w * 0.5, h)
      ..lineTo(0, h * 0.62)
      ..lineTo(0, h * 0.14)
      ..close();
  }

  @override
  bool shouldReclip(_ShieldClipper oldClipper) => false;
}
