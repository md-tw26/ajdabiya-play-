import 'dart:math' as math;

import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/app_palette.dart';
import 'package:ajdabiya_play/core/theme/material.dart';

/// How many different pictures [MediaArt] can draw.
const int kMediaArtVariants = 6;

/// Pictures drawn in code that stand in for photographs and videos: the demo
/// ships no photos of real places or people. The production app shows the
/// uploaded image in the same frame.
class MediaArt extends StatelessWidget {
  const MediaArt({super.key, this.variant = 0});

  final int variant;

  @override
  Widget build(BuildContext context) {
    final CustomPainter painter = switch (variant % kMediaArtVariants) {
      0 => const _DuskStadium(),
      1 => const _PitchFromAbove(),
      2 => const _GoalNet(),
      3 => const _EnergyBall(),
      4 => const _Trophy(),
      _ => const _Huddle(),
    };
    return ExcludeSemantics(
      child: CustomPaint(painter: painter, child: const SizedBox.expand()),
    );
  }
}

const Color _white = Color(0xFFFFFFFF);

void _ball(Canvas canvas, Offset c, double r) {
  canvas
    ..drawCircle(
      c + Offset(r * 0.12, r * 0.18),
      r,
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.25),
    )
    ..drawCircle(c, r, Paint()..color = _white);
  final Paint dark = Paint()..color = const Color(0xFF1A1A1A);
  final Path pentagon = Path();
  for (int i = 0; i < 5; i++) {
    final double a = -math.pi / 2 + i * 2 * math.pi / 5;
    final Offset p = c + Offset(math.cos(a), math.sin(a)) * (r * 0.38);
    if (i == 0) {
      pentagon.moveTo(p.dx, p.dy);
    } else {
      pentagon.lineTo(p.dx, p.dy);
    }
  }
  pentagon.close();
  canvas.drawPath(pentagon, dark);
  final Paint seam = Paint()
    ..color = const Color(0xFF1A1A1A)
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.07;
  for (int i = 0; i < 5; i++) {
    final double a = -math.pi / 2 + i * 2 * math.pi / 5;
    canvas
      ..drawLine(
        c + Offset(math.cos(a), math.sin(a)) * (r * 0.38),
        c + Offset(math.cos(a), math.sin(a)) * (r * 0.72),
        seam,
      )
      ..drawCircle(c + Offset(math.cos(a), math.sin(a)) * (r * 0.86), r * 0.16, dark);
  }
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..color = const Color(0x33000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.04,
  );
}

void _stripes(Canvas canvas, Rect area, Color a, Color b, int count) {
  final double h = area.height / count;
  for (int i = 0; i < count; i++) {
    canvas.drawRect(
      Rect.fromLTWH(area.left, area.top + i * h, area.width, h + 1),
      Paint()..color = i.isEven ? a : b,
    );
  }
}

/// A sunset over a floodlit stadium.
class _DuskStadium extends CustomPainter {
  const _DuskStadium();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF1B0B3B),
            Color(0xFF833AB4),
            Color(0xFFE1306C),
            Color(0xFFF77737),
            Color(0xFFFCAF45),
          ],
          stops: <double>[0, 0.3, 0.55, 0.78, 0.9],
        ).createShader(all),
    );
    final double horizon = size.height * 0.68;
    // The bowl of the stadium.
    final Path bowl = Path()
      ..moveTo(0, horizon)
      ..quadraticBezierTo(size.width * 0.5, horizon - size.height * 0.34, size.width, horizon)
      ..close();
    canvas.drawPath(bowl, Paint()..color = const Color(0xFF14091F));
    // Floodlight towers with a glow.
    for (final double x in <double>[0.14, 0.34, 0.66, 0.86]) {
      final double top = horizon - size.height * (x < 0.5 ? 0.30 : 0.30) * (1 - (x - 0.5).abs() * 0.5);
      final Offset head = Offset(size.width * x, top);
      canvas
        ..drawCircle(
          head,
          size.width * 0.07,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[_white.withValues(alpha: 0.85), _white.withValues(alpha: 0)],
            ).createShader(Rect.fromCircle(center: head, radius: size.width * 0.07)),
        )
        ..drawLine(
          head,
          Offset(head.dx, horizon),
          Paint()
            ..color = const Color(0xFF14091F)
            ..strokeWidth = size.width * 0.008,
        )
        ..drawRect(
          Rect.fromCenter(center: head, width: size.width * 0.05, height: size.height * 0.03),
          Paint()..color = _white,
        );
    }
    // The pitch.
    final Rect pitch = Rect.fromLTRB(0, horizon, size.width, size.height);
    _stripes(canvas, pitch, const Color(0xFF1B6B41), const Color(0xFF17603A), 6);
    canvas.drawLine(
      Offset(0, horizon + 1),
      Offset(size.width, horizon + 1),
      Paint()
        ..color = _white.withValues(alpha: 0.5)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A pitch seen from above with the ball on its way to goal.
class _PitchFromAbove extends CustomPainter {
  const _PitchFromAbove();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    _stripes(canvas, all, const Color(0xFF14522F), const Color(0xFF105029), 10);
    final Paint line = Paint()
      ..color = _white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final Rect field = all.deflate(size.shortestSide * 0.06);
    canvas
      ..drawRect(field, line)
      ..drawLine(Offset(field.left, field.center.dy), Offset(field.right, field.center.dy), line)
      ..drawCircle(field.center, size.shortestSide * 0.13, line)
      ..drawRect(
        Rect.fromCenter(
          center: Offset(field.center.dx, field.top + field.height * 0.1),
          width: field.width * 0.5,
          height: field.height * 0.2,
        ),
        line,
      )
      ..drawRect(
        Rect.fromCenter(
          center: Offset(field.center.dx, field.bottom - field.height * 0.1),
          width: field.width * 0.5,
          height: field.height * 0.2,
        ),
        line,
      );
    // The ball's path, in the brand gradient.
    final Path path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.85)
      ..quadraticBezierTo(size.width * 0.15, size.height * 0.4, size.width * 0.62, size.height * 0.2);
    canvas.drawPath(
      path,
      Paint()
        ..shader = AppGradients.brand.createShader(all)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * 0.022
        ..strokeCap = StrokeCap.round,
    );
    _ball(canvas, Offset(size.width * 0.66, size.height * 0.19), size.shortestSide * 0.07);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The ball in the back of the net.
class _GoalNet extends CustomPainter {
  const _GoalNet();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF0E2A1B), Color(0xFF17603A)],
        ).createShader(all),
    );
    final Rect frame = Rect.fromLTRB(
      size.width * 0.12,
      size.height * 0.16,
      size.width * 0.88,
      size.height * 0.74,
    );
    canvas.save();
    canvas.clipRect(frame);
    final Paint net = Paint()
      ..color = _white.withValues(alpha: 0.28)
      ..strokeWidth = 1.2;
    final double step = size.width * 0.045;
    for (double x = frame.left - frame.height; x < frame.right + frame.height; x += step) {
      canvas
        ..drawLine(Offset(x, frame.top), Offset(x + frame.height * 0.6, frame.bottom), net)
        ..drawLine(Offset(x + frame.height * 0.6, frame.top), Offset(x, frame.bottom), net);
    }
    canvas.restore();
    canvas.drawRect(
      frame,
      Paint()
        ..color = _white
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * 0.022
        ..strokeJoin = StrokeJoin.round,
    );
    _ball(canvas, Offset(frame.center.dx, frame.bottom - size.shortestSide * 0.12), size.shortestSide * 0.1);
    canvas.drawRect(
      Rect.fromLTRB(0, size.height * 0.74, size.width, size.height),
      Paint()..color = const Color(0xFF1B6B41),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Brand colors with big rings and a ball: for score and energy posts.
class _EnergyBall extends CustomPainter {
  const _EnergyBall();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    canvas.drawRect(all, Paint()..shader = AppGradients.brand.createShader(all));
    final Offset c = Offset(size.width * 0.5, size.height * 0.52);
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(
        c,
        size.shortestSide * (0.16 + i * 0.12),
        Paint()
          ..color = _white.withValues(alpha: 0.13)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    _ball(canvas, c, size.shortestSide * 0.2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A cup on a dark ground with the brand glow behind it.
class _Trophy extends CustomPainter {
  const _Trophy();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    canvas.drawRect(all, Paint()..color = const Color(0xFF0C0C0C));
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.45),
      size.shortestSide * 0.62,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                AppPalette.magenta.withValues(alpha: 0.55),
                AppPalette.purple.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.5, size.height * 0.45),
                radius: size.shortestSide * 0.62,
              ),
            ),
    );
    final double s = size.shortestSide;
    final double cx = size.width * 0.5;
    final Rect gold = Rect.fromLTWH(cx - s * 0.3, size.height * 0.2, s * 0.6, s * 0.6);
    final Paint fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFFFE08A), Color(0xFFFCAF45), Color(0xFFF77737)],
      ).createShader(gold);
    final Path cup = Path()
      ..moveTo(cx - s * 0.2, size.height * 0.24)
      ..lineTo(cx + s * 0.2, size.height * 0.24)
      ..quadraticBezierTo(cx + s * 0.2, size.height * 0.5, cx, size.height * 0.52)
      ..quadraticBezierTo(cx - s * 0.2, size.height * 0.5, cx - s * 0.2, size.height * 0.24)
      ..close();
    canvas
      ..drawPath(cup, fill)
      ..drawRect(
        Rect.fromCenter(center: Offset(cx, size.height * 0.585), width: s * 0.07, height: size.height * 0.09),
        fill,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, size.height * 0.66), width: s * 0.3, height: size.height * 0.07),
          Radius.circular(s * 0.015),
        ),
        fill,
      );
    final Paint handle = Paint()
      ..shader = fill.shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.035;
    for (final int dir in <int>[-1, 1]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx + dir * s * 0.215, size.height * 0.33),
          width: s * 0.16,
          height: s * 0.16,
        ),
        dir < 0 ? math.pi / 2 : -math.pi / 2,
        math.pi,
        false,
        handle,
      );
    }
    final math.Random rnd = math.Random(7);
    for (int i = 0; i < 18; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        1 + rnd.nextDouble() * 1.6,
        Paint()..color = _white.withValues(alpha: 0.3 + rnd.nextDouble() * 0.4),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Five players in a huddle, drawn as shapes.
class _Huddle extends CustomPainter {
  const _Huddle();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF405DE6), Color(0xFF833AB4), Color(0xFFC13584)],
        ).createShader(all),
    );
    final double s = size.shortestSide;
    final Offset c = Offset(size.width * 0.5, size.height * 0.56);
    final Paint body = Paint()..color = _white.withValues(alpha: 0.22);
    final Paint head = Paint()..color = _white.withValues(alpha: 0.85);
    for (int i = 0; i < 5; i++) {
      final double a = math.pi + (i - 2) * 0.62;
      final Offset p = c + Offset(math.cos(a) * s * 0.34, math.sin(a) * s * 0.16);
      canvas
        ..drawOval(Rect.fromCenter(center: p + Offset(0, s * 0.13), width: s * 0.26, height: s * 0.2), body)
        ..drawCircle(p, s * 0.06, head);
    }
    _ball(canvas, c + Offset(0, s * 0.2), s * 0.075);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
