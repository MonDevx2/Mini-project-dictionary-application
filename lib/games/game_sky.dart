import 'dart:async';
import 'dart:math';
import 'dart:ui' show VertexMode, Vertices;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/theme.dart';
import '../widgets/night.dart';
import 'game_art.dart';

/// The beat that every [Loop] follows, about 30 times a second.
///
/// An ordinary animation asks for every picture the screen can show, up to
/// 120 a second, for as long as it runs. For a sky that twinkles slowly behind
/// a game that only warms up the phone. The loops share one beat, so that they
/// move in the same picture.
class _Beat extends ChangeNotifier {
  _Beat._();
  static final instance = _Beat._();

  /// The rest after each picture. Waiting for the screen adds a few more.
  static const _rest = Duration(milliseconds: 25);

  /// Time to move on by, short after a break so that nothing jumps.
  Duration step = _longest;
  static const _longest = Duration(milliseconds: 50);

  Timer? _timer;
  Duration? _last;
  bool _drawing = false;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _wait();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (hasListeners) return;
    _timer?.cancel();
    _timer = null;
    _last = null;
  }

  void _wait() {
    if (_timer != null || _drawing || !hasListeners) return;
    _timer = Timer(_rest, () {
      _timer = null;
      _drawing = true;
      notifyListeners();
      // The next beat waits for the picture, which does not come while the
      // app is in the background.
      SchedulerBinding.instance
        ..addPostFrameCallback(_drawn)
        ..scheduleFrame();
    });
  }

  void _drawn(Duration now) {
    _drawing = false;
    final last = _last ?? now - _longest;
    step = now - last < _longest ? now - last : _longest;
    _last = now;
    _wait();
  }
}

/// A clock from 0 to 1 that starts over every [period]. It stands still when
/// the phone is set to show less motion, and while it is out of sight.
class Loop extends StatefulWidget {
  const Loop({super.key, required this.period, required this.builder});
  final Duration period;
  final Widget Function(BuildContext context, Animation<double> clock) builder;

  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, value: 0.2);
  bool _moving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final move = !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (move == _moving) return;
    _moving = move;
    move
        ? _Beat.instance.addListener(_step)
        : _Beat.instance.removeListener(_step);
  }

  void _step() => _c.value = (_c.value +
          _Beat.instance.step.inMicroseconds / widget.period.inMicroseconds) %
      1;

  @override
  void dispose() {
    if (_moving) _Beat.instance.removeListener(_step);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _c);
}

/// What stands on the horizon of a [GameSky].
enum Scenery { none, village, mountains, forest, planet, horizon }

/// A full-screen game: a living night sky with [child] in front.
class GameScaffold extends StatelessWidget {
  const GameScaffold(
      {super.key,
      required this.look,
      this.scenery = Scenery.none,
      required this.child});
  final GameLook look;
  final Scenery scenery;
  final Widget child;

  @override
  Widget build(BuildContext context) => NightTheme(
        child: Scaffold(
          backgroundColor: look.top,
          body: Stack(children: [
            // Keeps its size when the keyboard opens.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.sizeOf(context).height,
              child: ExcludeSemantics(child: GameSky(look, scenery)),
            ),
            Positioned.fill(child: child),
          ]),
        ),
      );
}

/// Night sky with twinkling stars, a shooting star now and then, and the
/// scenery of the game. The parts that stand still are drawn once and kept as
/// a picture; only the moving ones are painted again.
class GameSky extends StatefulWidget {
  const GameSky(this.look, this.scenery, {super.key});
  final GameLook look;
  final Scenery scenery;

  @override
  State<GameSky> createState() => _GameSkyState();
}

class _GameSkyState extends State<GameSky> {
  final _backdrop = SnapshotController(allowSnapshotting: true);

  @override
  void dispose() {
    _backdrop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        SnapshotWidget(
          controller: _backdrop,
          autoresize: true,
          child: CustomPaint(
              painter: _BackdropPainter(widget.look, widget.scenery)),
        ),
        RepaintBoundary(
          child: Loop(
            period: const Duration(seconds: 40),
            builder: (context, clock) => CustomPaint(
                painter: _LivingPainter(widget.look, widget.scenery, clock)),
          ),
        ),
      ]);
}

/// The parts that stand still.
class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.look, this.scenery);
  final GameLook look;
  final Scenery scenery;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              look.top,
              Color.lerp(look.top, look.bottom, 0.45)!,
              look.bottom,
            ],
            stops: const [0, 0.55, 1],
          ).createShader(Offset.zero & size));
    // Clouds of light far away.
    drawGlow(canvas, Offset(w * 0.05, h * 0.2), w * 0.75,
        look.glow.withValues(alpha: 0.34));
    drawGlow(canvas, Offset(w * 1.02, h * 0.46), w * 0.7,
        look.glow.withValues(alpha: 0.26));
    drawGlow(canvas, Offset(w * 0.4, h * 0.8), w * 0.7,
        look.accent.withValues(alpha: 0.08));

    final rnd = Random(9);
    final dot = Paint();
    for (var i = 0; i < 90; i++) {
      final y = pow(rnd.nextDouble(), 1.3) * h * 0.92;
      dot.color = Color.lerp(look.accent, Colors.white, rnd.nextDouble())!
          .withValues(alpha: 0.2 + rnd.nextDouble() * 0.45);
      canvas.drawCircle(
          Offset(rnd.nextDouble() * w, y), 0.5 + rnd.nextDouble() * 0.8, dot);
    }

    switch (scenery) {
      case Scenery.none:
        break;
      case Scenery.village:
        _moon(canvas, Offset(w * 0.17, h * 0.23), 30);
        _ridge(canvas, size, 104, 14, 0.4, 1.1, 0.24);
        _ridge(canvas, size, 78, 12, 2.4, 1.4, 0.5, trees: 12);
        _village(canvas, size);
      case Scenery.mountains:
        _milkyWay(canvas, size);
        _peaks(canvas, size, 150, 0.2, 3);
        _peaks(canvas, size, 96, 0.55, 8);
      case Scenery.forest:
        _ridge(canvas, size, 88, 12, 1.2, 1.2, 0.3, trees: 14);
        _ridge(canvas, size, 48, 9, 3.6, 1.5, 0.62, trees: 11);
      case Scenery.planet:
        _planet(canvas, Offset(w * 0.76, h * 0.165), min(w * 0.11, 46));
        drawOrb(canvas, Offset(w * 0.17, h * 0.14), 8, look.accent);
        _clouds(canvas, size);
      case Scenery.horizon:
        _horizon(canvas, size);
    }
  }

  void _moon(Canvas canvas, Offset c, double r) {
    drawGlow(canvas, c, r * 3.6, const Color(0x66FFE9B8));
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.4, -0.4),
            radius: 1.2,
            colors: [Color(0xFFFFF8E3), Color(0xFFFFE6A6), Color(0xFFEBC27A)],
          ).createShader(Rect.fromCircle(center: c, radius: r)));
    final crater = Paint()..color = const Color(0x33B98A3E);
    for (final (x, y, s) in const [
      (0.3, -0.35, 0.2),
      (-0.3, 0.25, 0.26),
      (0.35, 0.4, 0.14),
      (-0.45, -0.3, 0.1),
    ]) {
      canvas.drawCircle(c + Offset(x, y) * r, s * r, crater);
    }
  }

  /// A row of hills whose top is about [up] above the bottom edge. The higher
  /// [near], the darker they are.
  void _ridge(Canvas canvas, Size size, double up, double amp, double phase,
      double waves, double near,
      {int trees = 0}) {
    double y(double x) =>
        size.height -
        up +
        sin(x / size.width * pi * 2 * waves + phase) * amp +
        sin(x / size.width * pi * 5 + phase) * amp * 0.25;
    final top = Color.lerp(look.glow, look.top, 0.35 + near * 0.8)!;
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x < size.width + 6; x += 6) {
      path.lineTo(x, y(x));
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, Color.lerp(top, look.top, 0.55)!],
      ).createShader(
          Rect.fromLTRB(0, size.height - up - amp, size.width, size.height));
    final rnd = Random(trees);
    for (var i = 0; i < trees; i++) {
      final x = (i + 0.15 + rnd.nextDouble() * 0.7) / trees * size.width;
      _tree(canvas, Offset(x, y(x) + 3), 13 + rnd.nextDouble() * 15, paint);
    }
    canvas.drawPath(path, paint);
  }

  void _tree(Canvas canvas, Offset foot, double height, Paint paint) {
    for (final (from, to, wide) in const [
      (0.0, 0.55, 0.30),
      (0.28, 0.8, 0.24),
      (0.55, 1.0, 0.17),
    ]) {
      canvas.drawPath(
          Path()
            ..moveTo(foot.dx - height * wide, foot.dy - height * from)
            ..lineTo(foot.dx, foot.dy - height * to)
            ..lineTo(foot.dx + height * wide, foot.dy - height * from)
            ..close(),
          paint);
    }
  }

  /// A few houses with their lights on, in front of the hills.
  void _village(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double y(double x) => h - 40 + sin(x / w * pi * 2.4 + 1) * 8;
    final wall = Paint()..color = Color.lerp(look.glow, look.top, 0.78)!;
    final roof = Paint()..color = Color.lerp(look.glow, look.top, 0.62)!;
    for (final (f, s) in const [
      (0.12, 1.0),
      (0.22, 0.75),
      (0.66, 0.85),
      (0.78, 1.15),
      (0.89, 0.8),
    ]) {
      final x = f * w;
      final foot = y(x) + 4;
      final wide = 22.0 * s, high = 15.0 * s;
      final body = Rect.fromLTWH(x - wide / 2, foot - high, wide, high);
      drawGlow(canvas, body.center, wide * 1.3, const Color(0x40FFD66B));
      canvas.drawRect(body, wall);
      canvas.drawPath(
          Path()
            ..moveTo(body.left - 3 * s, body.top)
            ..lineTo(x, body.top - 11 * s)
            ..lineTo(body.right + 3 * s, body.top)
            ..close(),
          roof);
      final light = Paint()..color = const Color(0xFFFFDC85);
      for (final dx in [-5.0 * s, 5.0 * s]) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: Offset(x + dx, body.top + 6.5 * s),
                    width: 4.6 * s,
                    height: 5.4 * s),
                const Radius.circular(1)),
            light);
      }
    }
    final ground = Path()..moveTo(0, h);
    for (var x = 0.0; x < w + 6; x += 6) {
      ground.lineTo(x, y(x));
    }
    ground
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
        ground, Paint()..color = Color.lerp(look.glow, look.top, 0.86)!);
  }

  void _milkyWay(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.4);
    canvas.rotate(-0.95);
    final long = size.height * 0.62;
    canvas.save();
    canvas.scale(1, 0.2);
    drawGlow(canvas, Offset.zero, long, look.accent.withValues(alpha: 0.2));
    drawGlow(canvas, Offset(long * 0.2, 0), long * 0.55,
        const Color(0xFFFF9BD2).withValues(alpha: 0.16));
    canvas.restore();
    final rnd = Random(4);
    final dot = Paint();
    for (var i = 0; i < 130; i++) {
      final across = rnd.nextDouble() + rnd.nextDouble() + rnd.nextDouble();
      dot.color = Colors.white.withValues(alpha: 0.12 + rnd.nextDouble() * 0.4);
      canvas.drawCircle(
          Offset((rnd.nextDouble() * 2 - 1) * long, (across - 1.5) * 90),
          0.4 + rnd.nextDouble() * 0.7,
          dot);
    }
    canvas.restore();
  }

  void _peaks(Canvas canvas, Size size, double up, double near, int seed) {
    final rnd = Random(seed);
    final w = size.width, h = size.height;
    final color = Color.lerp(look.bottom, look.top, 0.35 + near * 0.8)!;
    final path = Path()..moveTo(-10, h);
    final snow = Path();
    var x = -30.0;
    var y = h - up * 0.5;
    path.lineTo(x, y);
    while (x < w + 30) {
      final wide = 46 + rnd.nextDouble() * 34;
      final top = Offset(x + wide, h - up * (0.75 + rnd.nextDouble() * 0.3));
      final low = Offset(top.dx + 34 + rnd.nextDouble() * 34,
          h - up * (0.4 + rnd.nextDouble() * 0.2));
      path
        ..lineTo(top.dx, top.dy)
        ..lineTo(low.dx, low.dy);
      final a = Offset.lerp(top, Offset(x, y), 0.26)!;
      final b = Offset.lerp(top, low, 0.3)!;
      snow
        ..moveTo(top.dx, top.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(top.dx + (b.dx - top.dx) * 0.3, b.dy - 4)
        ..lineTo(top.dx, a.dy + 5)
        ..lineTo(a.dx, a.dy)
        ..close();
      x = low.dx;
      y = low.dy;
    }
    path
      ..lineTo(w + 40, h)
      ..close();
    canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, look.top],
          ).createShader(Rect.fromLTRB(0, h - up, w, h)));
    canvas.drawPath(snow,
        Paint()..color = look.accent.withValues(alpha: 0.24 - near * 0.18));
  }

  void _planet(Canvas canvas, Offset c, double r) {
    drawGlow(canvas, c, r * 2.6, look.accent.withValues(alpha: 0.3));
    const tilt = -0.38;
    final ring =
        Rect.fromCenter(center: Offset.zero, width: r * 3.7, height: r * 0.95);
    Paint band(double width, double alpha) => Paint()
      ..color = const Color(0xFFFFE2B0).withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    void half(double from) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(tilt);
      canvas.drawArc(ring, from, pi, false, band(r * 0.17, 0.85));
      canvas.drawArc(
          ring.deflate(r * 0.2), from, pi, false, band(r * 0.07, 0.45));
      canvas.restore();
    }

    half(pi);
    drawOrb(canvas, c, r, const Color(0xFFF58FB6));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);
    for (final (y, t, a) in const [
      (-0.42, 0.16, 0.25),
      (0.12, 0.2, 0.22),
      (0.5, 0.12, 0.28),
    ]) {
      canvas.drawRect(
          Rect.fromCenter(
              center: Offset(0, y * r), width: r * 2.4, height: t * r),
          Paint()..color = const Color(0xFF9A2F7B).withValues(alpha: a));
    }
    canvas.restore();
    half(0);
  }

  void _clouds(Canvas canvas, Size size) {
    void row(double up, double r, Color color, int seed) {
      final rnd = Random(seed);
      final path = Path()
        ..addRect(Rect.fromLTRB(0, size.height - up, size.width, size.height));
      for (var x = -r; x < size.width + r;) {
        final s = r * (0.7 + rnd.nextDouble() * 0.6);
        path.addOval(Rect.fromCircle(
            center: Offset(x + s * 0.7, size.height - up + s * 0.25),
            radius: s));
        x += s * 1.25;
      }
      canvas.drawPath(path, Paint()..color = color);
    }

    final light = Color.lerp(look.bottom, look.accent, 0.3)!;
    row(46, 34, light.withValues(alpha: 0.3), 2);
    row(24, 28, light.withValues(alpha: 0.5), 5);
    row(2, 24, Color.lerp(look.bottom, look.top, 0.25)!, 7);
  }

  /// The edge of a large planet with the sun just behind it.
  void _horizon(Canvas canvas, Size size) {
    final r = size.width * 1.7;
    final c = Offset(size.width / 2, size.height + r - 92);
    drawGlow(canvas, Offset(size.width * 0.5, size.height - 80),
        size.width * 0.8, look.accent.withValues(alpha: 0.4));
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              look.top,
              look.top,
              Color.lerp(look.glow, look.top, 0.45)!,
              Color.lerp(look.glow, look.accent, 0.3)!,
              look.accent,
            ],
            stops: const [0, 0.88, 0.955, 0.992, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)));
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.look != look || old.scenery != scenery;
}

/// The parts that move. [clock] runs through 40 seconds; every cycle fits it a
/// whole number of times, so that nothing jumps when it starts over.
class _LivingPainter extends CustomPainter {
  _LivingPainter(this.look, this.scenery, this.clock) : super(repaint: clock);
  final GameLook look;
  final Scenery scenery;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    if (scenery == Scenery.forest) _aurora(canvas, size, t);
    _twinkle(canvas, size, t);
    _shootingStar(canvas, size, t);
    if (scenery == Scenery.village) _drizzle(canvas, size, t);
  }

  void _twinkle(Canvas canvas, Size size, double t) {
    final rnd = Random(21 + scenery.index);
    final paint = Paint();
    for (var i = 0; i < 22; i++) {
      final c = Offset(rnd.nextDouble() * size.width,
          (0.03 + rnd.nextDouble() * 0.72) * size.height);
      final cycles = 8 + rnd.nextInt(9);
      final v = 0.5 + 0.5 * sin((t * cycles + rnd.nextDouble()) * pi * 2);
      final color =
          i % 4 == 0 ? Night.star : Color.lerp(look.accent, Colors.white, 0.6)!;
      if (i % 3 == 0) {
        paint.color = color.withValues(alpha: 0.25 + 0.7 * v);
        canvas.drawPath(sparklePath(c, 3.5 + 3.5 * v, 0.14), paint);
      } else {
        paint.color = color.withValues(alpha: 0.12 * v);
        canvas.drawCircle(c, 4.5, paint);
        paint.color = color.withValues(alpha: 0.35 + 0.6 * v);
        canvas.drawCircle(c, 1 + 0.5 * v, paint);
      }
    }
  }

  void _shootingStar(Canvas canvas, Size size, double t) {
    const flights = 5;
    final at = t * flights;
    final n = at.floor() % flights;
    final v = (at - at.floor()) / 0.11; // under a second of every eight
    if (v >= 1) return;
    final rnd = Random(n * 7 + 3);
    final from = Offset((0.45 + rnd.nextDouble() * 0.6) * size.width,
        (0.06 + rnd.nextDouble() * 0.2) * size.height);
    final way = Offset(-size.width * 0.75, size.width * 0.36);
    final head = from + way * v;
    final tail = from + way * max(0, v - 0.28);
    final alpha = sin(v * pi);
    canvas.drawLine(
        tail,
        head,
        Paint()
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: alpha),
            ],
          ).createShader(Rect.fromPoints(tail, head).inflate(0.5)));
    drawGlow(canvas, head, 9, Colors.white.withValues(alpha: 0.7 * alpha));
  }

  /// Thin rain behind the falling words.
  void _drizzle(Canvas canvas, Size size, double t) {
    final rnd = Random(5);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.2;
    for (var i = 0; i < 26; i++) {
      final x = rnd.nextDouble() * size.width;
      final falls = 22 + rnd.nextInt(14);
      final v = (t * falls + rnd.nextDouble()) % 1;
      final length = 12 + rnd.nextDouble() * 16;
      final y = v * (size.height + 40) - 20;
      paint.color =
          look.accent.withValues(alpha: 0.1 + rnd.nextDouble() * 0.14);
      canvas.drawLine(Offset(x, y - length), Offset(x, y), paint);
    }
  }

  /// Three curtains of light, brightest at their lower edge.
  void _aurora(Canvas canvas, Size size, double t) {
    const steps = 48;
    final w = size.width, h = size.height;
    for (final (i, (y, high, color)) in [
      (0.20, 0.17, const Color(0xFFB79CFF)),
      (0.27, 0.20, const Color(0xFF63C8FF)),
      (0.35, 0.24, look.accent),
    ].indexed) {
      final points = <Offset>[];
      final colors = <Color>[];
      for (var n = 0; n <= steps; n++) {
        final f = n / steps;
        final low = h * y +
            sin(f * pi * 2.2 + i * 1.7 + t * pi * 2 * (i + 2)) * 26 +
            sin(f * pi * 4.6 - t * pi * 2 * (i + 1)) * 10;
        // Folds in the curtain.
        final fold = 0.55 +
            0.25 * sin(f * pi * 9 + i + t * pi * 2 * (i + 3)) +
            0.2 * sin(f * pi * 23 - t * pi * 2 * 5);
        points
          ..add(Offset(f * w, low - h * high))
          ..add(Offset(f * w, low))
          ..add(Offset(f * w, low + 30));
        colors
          ..add(color.withValues(alpha: 0))
          ..add(color.withValues(alpha: 0.34 * fold))
          ..add(color.withValues(alpha: 0));
      }
      final indices = [
        for (var n = 0; n < steps; n++)
          for (final row in const [0, 1]) ...[
            n * 3 + row,
            n * 3 + row + 1,
            n * 3 + row + 3,
            n * 3 + row + 1,
            n * 3 + row + 3,
            n * 3 + row + 4,
          ],
      ];
      canvas.drawVertices(
          Vertices(VertexMode.triangles, points,
              colors: colors, indices: indices),
          BlendMode.dst,
          Paint()..blendMode = BlendMode.plus);
    }
  }

  @override
  bool shouldRepaint(_LivingPainter old) =>
      old.look != look || old.scenery != scenery;
}
