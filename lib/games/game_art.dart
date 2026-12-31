import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The colours of one game. Gold stays the colour of a right answer in all of
/// them.
class GameLook {
  const GameLook(
      {required this.accent,
      required this.top,
      required this.bottom,
      required this.glow});

  /// Light enough to carry [Night.ink] text.
  final Color accent;
  final Color top;
  final Color bottom;
  final Color glow;

  static const hub = GameLook(
      accent: Night.star,
      top: Color(0xFF0F1138),
      bottom: Color(0xFF1C1E5A),
      glow: Color(0xFF4F46C8));
  static const stars = GameLook(
      accent: Color(0xFFC3B4FF),
      top: Color(0xFF0D0E33),
      bottom: Color(0xFF33256F),
      glow: Color(0xFF7446D8));
  static const rain = GameLook(
      accent: Color(0xFF93D5FF),
      top: Color(0xFF0C1440),
      bottom: Color(0xFF2A4A9C),
      glow: Color(0xFF2F6BE0));
  static const listen = GameLook(
      accent: Color(0xFF8CEBD2),
      top: Color(0xFF0B1338),
      bottom: Color(0xFF155062),
      glow: Color(0xFF1C9C95));
  static const spell = GameLook(
      accent: Color(0xFFFFB8D6),
      top: Color(0xFF150F3D),
      bottom: Color(0xFF54276E),
      glow: Color(0xFFB03E9E));
  static const quiz = GameLook(
      accent: Color(0xFFFFC093),
      top: Color(0xFF13113B),
      bottom: Color(0xFF55305F),
      glow: Color(0xFFC25A5E));
  static const speak = GameLook(
      accent: Color(0xFFC9EE8A),
      top: Color(0xFF0E1838),
      bottom: Color(0xFF2B5747),
      glow: Color(0xFF4E963F));
  static const fill = GameLook(
      accent: Color(0xFFF3DFBE),
      top: Color(0xFF16122F),
      bottom: Color(0xFF55424B),
      glow: Color(0xFFAD7B3E));
}

/// The darker side of something in [color] that has some thickness.
Color sideOf(Color color) {
  final hsl = HSLColor.fromColor(color);
  return hsl
      .withSaturation(hsl.saturation * 0.62)
      .withLightness(hsl.lightness * 0.6)
      .toColor();
}

/// A four-pointed twinkle.
Path sparklePath(Offset c, double r, [double waist = 0.16]) {
  final w = r * waist;
  return Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + w, c.dy - w, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + w, c.dy + w, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - w, c.dy + w, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - w, c.dy - w, c.dx, c.dy - r)
    ..close();
}

/// A five-pointed star with soft corners.
Path starPath(Offset c, double r, {double turn = 0}) {
  final points = [
    for (var i = 0; i < 10; i++)
      c +
          Offset(cos(-pi / 2 + turn + i * pi / 5),
                  sin(-pi / 2 + turn + i * pi / 5)) *
              (i.isEven ? r * 1.1 : r * 0.62),
  ];
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final p = points[i];
    final soft = i.isEven ? 0.36 : 0.2;
    final from = Offset.lerp(p, points[(i + 9) % 10], soft)!;
    final to = Offset.lerp(p, points[(i + 1) % 10], soft)!;
    i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
    path.quadraticBezierTo(p.dx, p.dy, to.dx, to.dy);
  }
  return path..close();
}

/// A soft round light.
void drawGlow(Canvas canvas, Offset c, double r, Color color) {
  final rect = Rect.fromCircle(center: c, radius: r);
  canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color,
            color.withValues(alpha: color.a * 0.38),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(rect));
}

/// A shiny ball lit from the upper left.
void drawOrb(Canvas canvas, Offset c, double r, Color color) {
  final rect = Rect.fromCircle(center: c, radius: r);
  canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.5),
          radius: 1.15,
          colors: [
            Color.lerp(color, Colors.white, 0.85)!,
            Color.lerp(color, Colors.white, 0.25)!,
            color,
            Color.lerp(color, Night.ink, 0.22)!,
          ],
          stops: const [0, 0.42, 0.75, 1],
        ).createShader(rect));
  canvas.drawArc(
      rect.deflate(r * 0.1),
      pi * 1.08,
      pi * 0.38,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.07);
}

/// A light tail that widens from [tip] down to [to].
void drawTail(Canvas canvas, Offset tip, Offset to, double width, Color color) {
  final path = Path()
    ..moveTo(tip.dx, tip.dy)
    ..quadraticBezierTo(
        to.dx - width * 0.42, (tip.dy + to.dy) / 2, to.dx - width / 2, to.dy)
    ..lineTo(to.dx + width / 2, to.dy)
    ..quadraticBezierTo(
        to.dx + width * 0.42, (tip.dy + to.dy) / 2, tip.dx, tip.dy)
    ..close();
  canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0), color],
        ).createShader(Rect.fromPoints(
            tip - Offset(width / 2, 0), to + Offset(width / 2, 0))));
}

enum GameArt { stars, rain, sound, letters, choices, voice, gap }

/// The picture of a game: a small scene on a 96 × 96 grid.
class GamePicture extends StatelessWidget {
  const GamePicture(this.art, this.look, {super.key, this.size = 88});
  final GameArt art;
  final GameLook look;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: CustomPaint(
            size: Size.square(size), painter: _PicturePainter(art, look)),
      );
}

class _PicturePainter extends CustomPainter {
  const _PicturePainter(this.art, this.look);
  final GameArt art;
  final GameLook look;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 96);
    const box = Rect.fromLTWH(0, 0, 96, 96);
    canvas.drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(look.bottom, look.glow, 0.35)!,
              Color.lerp(look.glow, look.accent, 0.22)!,
            ],
          ).createShader(box));
    drawGlow(
        canvas, const Offset(76, 12), 58, look.accent.withValues(alpha: 0.45));
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.7);
    for (final p in const [
      Offset(12, 14),
      Offset(84, 40),
      Offset(24, 82),
      Offset(60, 10),
    ]) {
      canvas.drawCircle(p, 1.1, dot);
    }
    switch (art) {
      case GameArt.stars:
        _stars(canvas);
      case GameArt.rain:
        _rain(canvas);
      case GameArt.sound:
        _sound(canvas);
      case GameArt.letters:
        _letters(canvas);
      case GameArt.choices:
        _choices(canvas);
      case GameArt.voice:
        _voice(canvas);
      case GameArt.gap:
        _gap(canvas);
    }
  }

  void _stars(Canvas canvas) {
    const points = [
      Offset(18, 62),
      Offset(38, 28),
      Offset(74, 34),
      Offset(62, 72),
    ];
    final path = Path()..addPolygon(points, true);
    Paint line(double w, double a) => Paint()
      ..color = Night.star.withValues(alpha: a)
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w;
    canvas.drawPath(path, line(6, 0.18));
    canvas.drawPath(path, line(1.8, 0.95));
    for (final (i, p) in points.indexed) {
      drawGlow(canvas, p, i == 1 ? 20 : 14, Night.star.withValues(alpha: 0.8));
      canvas.drawPath(sparklePath(p, i == 1 ? 13 : 9, 0.24),
          Paint()..color = i == 1 ? Colors.white : const Color(0xFFFFE9AE));
    }
  }

  void _rain(Canvas canvas) {
    canvas.drawPath(
        Path()
          ..moveTo(0, 84)
          ..quadraticBezierTo(26, 70, 52, 82)
          ..quadraticBezierTo(76, 92, 96, 78)
          ..lineTo(96, 96)
          ..lineTo(0, 96)
          ..close(),
        Paint()..color = look.top.withValues(alpha: 0.75));
    for (final (x, y, r, c) in const [
      (21.0, 40.0, 11.0, Color(0xFFD9E8FF)),
      (76.0, 34.0, 10.0, Color(0xFFD9E8FF)),
      (48.0, 60.0, 15.0, Night.star),
    ]) {
      final o = Offset(x, y);
      drawTail(canvas, o - Offset(0, r * 3.1), o, r * 1.7,
          c.withValues(alpha: 0.65));
      drawGlow(canvas, o, r * 1.7, c.withValues(alpha: 0.55));
      drawOrb(canvas, o, r, c);
    }
  }

  void _sound(Canvas canvas) {
    const c = Offset(48, 48);
    for (final (r, a) in const [(42.0, 0.22), (33.0, 0.4)]) {
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = Colors.white.withValues(alpha: a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
    drawGlow(canvas, c, 38, Night.star.withValues(alpha: 0.6));
    canvas.drawCircle(
        c.translate(0, 3), 23, Paint()..color = sideOf(Night.star));
    drawOrb(canvas, c, 23, Night.star);
    final bar = Paint()
      ..color = Night.ink
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final (x, h) in const [
      (37.0, 4.0),
      (44.0, 11.0),
      (51.0, 7.0),
      (58.0, 3.0)
    ]) {
      canvas.drawLine(Offset(x, 48 - h), Offset(x, 48 + h), bar);
    }
  }

  void _voice(Canvas canvas) {
    drawGlow(
        canvas, const Offset(48, 42), 40, Night.star.withValues(alpha: 0.6));
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4;
    canvas
      ..drawArc(
          const Rect.fromLTWH(28, 24, 40, 42), 0.15, pi - 0.3, false, line)
      ..drawLine(const Offset(48, 66), const Offset(48, 78), line)
      ..drawLine(const Offset(37, 78), const Offset(59, 78), line);
    final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(36, 14, 24, 42), const Radius.circular(12));
    canvas.drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(Night.star, Colors.white, 0.6)!,
              Night.star,
            ],
          ).createShader(body.outerRect));
    line
      ..color = look.accent
      ..strokeWidth = 3;
    for (final (x, h) in const [(18.0, 9.0), (10.0, 4.0)]) {
      canvas
        ..drawLine(Offset(x, 38 - h), Offset(x, 38 + h), line)
        ..drawLine(Offset(96 - x, 38 - h), Offset(96 - x, 38 + h), line);
    }
  }

  void _letters(Canvas canvas) {
    void tile(String t, Offset c, double turn, Color color) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(turn);
      final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 29, height: 29),
          const Radius.circular(8));
      canvas.drawRRect(
          r.shift(const Offset(0, 4)), Paint()..color = sideOf(color));
      canvas.drawRRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(color, Colors.white, 0.6)!, color],
            ).createShader(r.outerRect));
      final p = TextPainter(
        text: TextSpan(
            text: t,
            style: const TextStyle(
                fontFamily: 'LINESeedSansTH',
                fontSize: 18,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: Night.ink)),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
      canvas.restore();
    }

    drawGlow(
        canvas, const Offset(48, 42), 40, Night.star.withValues(alpha: 0.5));
    tile('A', const Offset(23, 56), -0.2, const Color(0xFFE9E4FF));
    tile('C', const Offset(73, 56), 0.2, const Color(0xFFE9E4FF));
    tile('B', const Offset(48, 38), 0, Night.star);
    canvas.drawPath(sparklePath(const Offset(76, 24), 7, 0.2),
        Paint()..color = Colors.white);
  }

  void _choices(Canvas canvas) {
    for (final (i, y) in const [18.0, 39.0, 60.0].indexed) {
      final on = i == 1;
      final color = on ? Night.star : const Color(0xFFEDE6FB);
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(on ? 14 : 20, y, on ? 68 : 56, 15),
          const Radius.circular(7.5));
      if (on) {
        drawGlow(canvas, r.center, 48, Night.star.withValues(alpha: 0.45));
      }
      canvas.drawRRect(
          r.shift(const Offset(0, 3)), Paint()..color = sideOf(color));
      canvas.drawRRect(r, Paint()..color = color);
      canvas.drawCircle(Offset(r.left + 8.5, y + 7.5), 3.6,
          Paint()..color = Night.ink.withValues(alpha: on ? 1 : 0.35));
      if (!on) continue;
      canvas.drawPath(
          Path()
            ..moveTo(66, 46)
            ..lineTo(70, 50)
            ..lineTo(76, 42.5),
          Paint()
            ..color = Night.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }
  }

  void _gap(Canvas canvas) {
    canvas
      ..save()
      ..translate(48, 50)
      ..rotate(-0.07)
      ..translate(-48, -50);
    final page = RRect.fromRectAndRadius(
        const Rect.fromLTWH(15, 17, 66, 66), const Radius.circular(11));
    canvas
      ..drawRRect(
          page.shift(const Offset(0, 4)), Paint()..color = sideOf(look.accent))
      ..drawRRect(page, Paint()..color = const Color(0xFFFFF6E3));
    // Lines of writing; the second lacks a word.
    final line = Paint()
      ..color = Night.ink.withValues(alpha: 0.4)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final (y, from, to) in const [
      (31.0, 26.0, 70.0),
      (49.0, 26.0, 32.0),
      (49.0, 67.0, 70.0),
      (69.0, 26.0, 56.0),
    ]) {
      canvas.drawLine(Offset(from, y), Offset(to, y), line);
    }
    drawGlow(
        canvas, const Offset(49, 49), 26, Night.star.withValues(alpha: 0.7));
    final word = RRect.fromRectAndRadius(
        const Rect.fromLTWH(37, 40, 25, 17), const Radius.circular(6));
    canvas
      ..drawRRect(
          word.shift(const Offset(0, 3)), Paint()..color = sideOf(Night.star))
      ..drawRRect(word, Paint()..color = Night.star)
      ..drawLine(
          const Offset(43, 48.5),
          const Offset(56, 48.5),
          Paint()
            ..color = Night.ink
            ..strokeWidth = 3.5
            ..strokeCap = StrokeCap.round)
      ..restore();
  }

  @override
  bool shouldRepaint(_PicturePainter old) => old.art != art || old.look != look;
}
