import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'game_art.dart';

enum ParticleShape { dot, sparkle, paper, ring }

/// A single confetti / spark particle. A ring stays in place and widens to
/// its [size].
class Particle {
  Particle({
    required this.pos,
    required this.vel,
    required this.color,
    required this.size,
    required this.life,
    this.spin = 0,
    this.shape = ParticleShape.dot,
  });
  Offset pos;
  Offset vel;
  final Color color;
  final double size;
  final double life; // seconds
  double age = 0;
  double angle = 0;
  final double spin;
  final ParticleShape shape;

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
      if (p.shape == ParticleShape.ring) continue;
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

  /// Spawns [count] particles at [origin] (local coordinates), and with
  /// [ring] a wave of light around them.
  void burst(Offset origin,
      {int count = 28,
      List<Color>? colors,
      double speed = 380,
      bool confetti = false,
      bool ring = false}) {
    final palette = colors ??
        const [
          Color(0xFFFFD54F),
          Color(0xFF4FC3F7),
          Color(0xFFF06292),
          Color(0xFF81C784),
          Color(0xFFBA68C8),
        ];
    if (ring) {
      for (final (size, life) in const [(92.0, 0.5), (64.0, 0.4)]) {
        _particles.add(Particle(
            pos: origin,
            vel: Offset.zero,
            color: palette.first,
            size: size,
            life: life,
            shape: ParticleShape.ring));
      }
    }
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
        shape: confetti && _rnd.nextBool()
            ? ParticleShape.paper
            : _rnd.nextInt(3) == 0
                ? ParticleShape.sparkle
                : ParticleShape.dot,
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
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ParticlePainter(_particles),
          size: Size.infinite,
        ),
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
      switch (p.shape) {
        case ParticleShape.dot:
          canvas.drawCircle(p.pos, s / 2, paint);
        case ParticleShape.sparkle:
          canvas.drawPath(sparklePath(p.pos, s * 1.3, 0.2), paint);
        case ParticleShape.paper:
          canvas.save();
          canvas.translate(p.pos.dx, p.pos.dy);
          canvas.rotate(p.angle);
          canvas.drawRect(
              Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.6),
              paint);
          canvas.restore();
        case ParticleShape.ring:
          final grown = Curves.easeOutCubic.transform(p.t);
          canvas.drawCircle(
              p.pos,
              p.size * (0.4 + 0.6 * grown),
              Paint()
                ..color = p.color.withValues(alpha: 0.8 * (1 - p.t))
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1 + 7 * (1 - p.t));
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
