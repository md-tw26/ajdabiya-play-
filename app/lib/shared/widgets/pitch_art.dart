import 'package:ajdabiya_play/core/theme/material.dart';

enum PitchStyle { day, night }

/// A drawn pitch that stands in for venue and match photos.
///
/// The demo ships no photographs of real places or people.
class PitchArt extends StatelessWidget {
  const PitchArt({super.key, this.style = PitchStyle.day});

  final PitchStyle style;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        painter: style == PitchStyle.day ? const _DayPitchPainter() : const _NightPitchPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

const Color _grassDark = Color(0xFF17603A);
const Color _grassLight = Color(0xFF1B6B41);
const Color _white = Color(0xFFFFFFFF);

class _DayPitchPainter extends CustomPainter {
  const _DayPitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    const int stripes = 8;
    final double stripe = size.width / stripes;
    for (int i = 0; i < stripes; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * stripe, 0, stripe + 1, size.height),
        Paint()..color = i.isEven ? _grassLight : _grassDark,
      );
    }

    final Paint line = Paint()
      ..color = _white.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 + size.shortestSide * 0.004;
    final double inset = size.width * 0.06;
    final Offset center = bounds.center;
    canvas
      ..drawLine(Offset(inset, 0), Offset(inset, size.height), line)
      ..drawLine(Offset(size.width - inset, 0), Offset(size.width - inset, size.height), line)
      ..drawLine(Offset(inset, center.dy), Offset(size.width - inset, center.dy), line)
      ..drawCircle(center, size.shortestSide * 0.14, line);

    final double boxWidth = size.width * 0.5;
    final double boxHeight = size.height * 0.2;
    canvas
      ..drawRect(Rect.fromLTWH((size.width - boxWidth) / 2, -4, boxWidth, boxHeight + 4), line)
      ..drawRect(
        Rect.fromLTWH((size.width - boxWidth) / 2, size.height - boxHeight, boxWidth, boxHeight + 4),
        line,
      )
      ..drawCircle(center, 4, Paint()..color = _white)
      ..drawCircle(
        Offset(size.width * 0.6, size.height * 0.66),
        size.shortestSide * 0.025,
        Paint()..color = _white,
      );

    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0x00000000), Color(0x8C000000)],
          stops: <double>[0.55, 1],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_DayPitchPainter oldDelegate) => false;
}

class _NightPitchPainter extends CustomPainter {
  const _NightPitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final double horizon = size.height * 0.7;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF070B18), Color(0xFF16243F)],
        ).createShader(bounds),
    );
    canvas
      ..drawRect(Rect.fromLTWH(0, horizon, size.width, size.height - horizon), Paint()..color = _grassDark)
      ..drawRect(Rect.fromLTWH(0, horizon, size.width, size.height * 0.04), Paint()..color = _grassLight);

    // Two floodlight towers.
    final Paint mast = Paint()
      ..color = const Color(0xFF5C6A85)
      ..strokeWidth = 3;
    for (final double x in <double>[size.width * 0.3, size.width * 0.7]) {
      final double top = size.height * 0.22;
      canvas
        ..drawLine(Offset(x, top), Offset(x, horizon), mast)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, top), width: 54, height: 12),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xFF5C6A85),
        );
      for (final double dx in <double>[-16, 0, 16]) {
        final Offset lamp = Offset(x + dx, top);
        canvas
          ..drawCircle(lamp, 10, Paint()..color = _white.withValues(alpha: 0.18))
          ..drawCircle(lamp, 4, Paint()..color = _white);
      }
    }

    // The goal and its net.
    final double goalWidth = size.width * 0.36;
    final double goalLeft = (size.width - goalWidth) / 2;
    final double goalTop = horizon - size.height * 0.24;
    final Paint net = Paint()
      ..color = _white.withValues(alpha: 0.3)
      ..strokeWidth = 1;
    for (double x = goalLeft; x <= goalLeft + goalWidth; x += goalWidth / 10) {
      canvas.drawLine(Offset(x, goalTop), Offset(x, horizon), net);
    }
    for (double y = goalTop; y <= horizon; y += (horizon - goalTop) / 6) {
      canvas.drawLine(Offset(goalLeft, y), Offset(goalLeft + goalWidth, y), net);
    }
    canvas.drawPath(
      Path()
        ..moveTo(goalLeft, horizon)
        ..lineTo(goalLeft, goalTop)
        ..lineTo(goalLeft + goalWidth, goalTop)
        ..lineTo(goalLeft + goalWidth, horizon),
      Paint()
        ..color = _white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.88),
      size.shortestSide * 0.03,
      Paint()..color = _white,
    );
  }

  @override
  bool shouldRepaint(_NightPitchPainter oldDelegate) => false;
}
