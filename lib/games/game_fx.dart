import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// A single confetti / spark particle.
class Particle {
  Particle({
    required this.pos,
    required this.vel,
    required this.color,
    required this.size,
    required this.life,
    this.spin = 0,
    this.square = false,
  });
  Offset pos;
  Offset vel;
  final Color color;
  final double size;
  final double life; // seconds
  double age = 0;
  double angle = 0;
  final double spin;
  final bool square;

  double get t => (age / life).clamp(0.0, 1.0);
  bool get dead => age >= life;
}

/// Simple particle system driven by its own ticker. Call [burst] to spawn.
class ParticleField extends StatefulWidget {
  const ParticleField({super.key, this.gravity = 600});
  final double gravity;

  @override
  State<ParticleField> createState() => ParticleFieldState();
}

class ParticleFieldState extends State<ParticleField>
    with SingleTickerProviderStateMixin {
  final _rnd = Random();
  final _particles = <Particle>[];
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    for (final p in _particles) {
      p.age += dt;
      p.vel = p.vel + Offset(0, widget.gravity * dt);
      p.vel = p.vel * (1 - 0.8 * dt);
      p.pos = p.pos + p.vel * dt;
      p.angle += p.spin * dt;
    }
    _particles.removeWhere((p) => p.dead);
    if (_particles.isEmpty) {
      _ticker.stop();
      _last = Duration.zero;
    }
    setState(() {});
  }

  /// Spawns [count] particles at [origin] (local coordinates).
  void burst(Offset origin,
      {int count = 28,
      List<Color>? colors,
      double speed = 380,
      bool confetti = false}) {
    final palette = colors ??
        const [
          Color(0xFFFFD54F),
          Color(0xFF4FC3F7),
          Color(0xFFF06292),
          Color(0xFF81C784),
          Color(0xFFBA68C8),
        ];
    for (var i = 0; i < count; i++) {
      final a = _rnd.nextDouble() * pi * 2;
      final v = speed * (0.35 + _rnd.nextDouble() * 0.65);
      _particles.add(Particle(
        pos: origin,
        vel: Offset(cos(a) * v, sin(a) * v - (confetti ? speed * 0.6 : 0)),
        color: palette[_rnd.nextInt(palette.length)],
        size: confetti ? 6 + _rnd.nextDouble() * 6 : 3 + _rnd.nextDouble() * 5,
        life: 0.6 + _rnd.nextDouble() * (confetti ? 1.4 : 0.6),
        spin: (_rnd.nextDouble() - 0.5) * 12,
        square: confetti && _rnd.nextBool(),
      ));
    }
    if (!_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _ParticlePainter(_particles),
        size: Size.infinite,
      ),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.particles);
  final List<Particle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      paint.color = p.color.withValues(alpha: 1 - p.t * p.t);
      final s = p.size * (1 - p.t * 0.4);
      if (p.square) {
        canvas.save();
        canvas.translate(p.pos.dx, p.pos.dy);
        canvas.rotate(p.angle);
        canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.6),
            paint);
        canvas.restore();
      } else {
        canvas.drawCircle(p.pos, s / 2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => true;
}

/// Shakes its child horizontally when [shake] is called.
class Shaker extends StatefulWidget {
  const Shaker({super.key, required this.child});
  final Widget child;

  @override
  State<Shaker> createState() => ShakerState();
}

class ShakerState extends State<Shaker> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));

  void shake() => _c.forward(from: 0);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value;
        final dx = sin(t * pi * 6) * 12 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Slowly drifting soft blobs, used as an animated game background.
class AnimatedBlobBackground extends StatefulWidget {
  const AnimatedBlobBackground(
      {super.key, required this.colors, this.child, this.stars = false});
  final List<Color> colors;
  final Widget? child;
  final bool stars;

  @override
  State<AnimatedBlobBackground> createState() => _AnimatedBlobBackgroundState();
}

class _AnimatedBlobBackgroundState extends State<AnimatedBlobBackground>
    with SingleTickerProviderStateMixin {
  late final _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 20))
        ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => CustomPaint(
        painter: _BlobPainter(_c.value, widget.colors, widget.stars),
        child: child,
      ),
      child: widget.child,
    );
  }
}

class _BlobPainter extends CustomPainter {
  _BlobPainter(this.t, this.colors, this.stars);
  final double t;
  final List<Color> colors;
  final bool stars;

  static final _starPos = List.generate(
      40, (i) => Offset((i * 73 % 100) / 100, (i * 37 % 100) / 100));

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.first, colors.last],
        ).createShader(rect),
    );
    if (stars) {
      final p = Paint()..color = Colors.white;
      for (final (i, s) in _starPos.indexed) {
        final tw = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * pi * 2 * 3 + i));
        p.color = Colors.white.withValues(alpha: 0.5 * tw);
        canvas.drawCircle(Offset(s.dx * size.width, s.dy * size.height * 0.8),
            1 + (i % 3) * 0.6, p);
      }
    }
    for (var i = 0; i < colors.length; i++) {
      final a = t * pi * 2 + i * 2.1;
      final c = Offset(
        size.width * (0.5 + 0.4 * sin(a * (i.isEven ? 1 : -1))),
        size.height * (0.3 + 0.35 * cos(a * 0.8 + i)),
      );
      final r = size.shortestSide * (0.45 + 0.1 * i);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            colors[i].withValues(alpha: 0.45),
            colors[i].withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_BlobPainter old) => old.t != t;
}

/// Fades and slides its child in after [delay]; used for staggered lists.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 24),
  });
  final Widget child;
  final Duration delay;
  final Offset offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450));
  late final _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(
          offset: widget.offset * (1 - _a.value),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Number that counts up/down smoothly when its value changes.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount(this.value, {super.key, this.style});
  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}', style: style),
    );
  }
}

/// Scales down slightly while pressed, for tactile buttons and cards.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown:
          widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.95 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
