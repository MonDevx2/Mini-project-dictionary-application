import 'dart:math';

import 'package:flutter/material.dart';

import '../core/review.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
import 'game_art.dart';
import 'game_fx.dart';
import 'game_sky.dart';
import 'game_ui.dart';

/// Animated end-of-game card shared by the games.
class GameOverCard extends StatefulWidget {
  const GameOverCard({
    super.key,
    required this.title,
    required this.score,
    required this.best,
    required this.isBest,
    required this.xp,
    required this.review,
    required this.onReplay,
    required this.onExit,
    this.subtitle,
    this.total,
  });

  final String title;
  final String? subtitle;
  final int score;

  /// Shows the score as a part of this number, for games with a fixed length.
  final int? total;
  final int best;
  final bool isBest;
  final int xp;
  final List<(String, String)> review;
  final VoidCallback onReplay;
  final VoidCallback onExit;

  @override
  State<GameOverCard> createState() => _GameOverCardState();
}

class _GameOverCardState extends State<GameOverCard> {
  static const _medal = 116.0;
  final _fieldKey = GlobalKey<ParticleFieldState>();

  @override
  void initState() {
    super.initState();
    if (!widget.isBest) return;
    Future.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      final size = MediaQuery.sizeOf(context);
      _fieldKey.currentState?.burst(Offset(size.width / 2, size.height * 0.24),
          count: 90, confetti: true, speed: 620);
    });
  }

  @override
  Widget build(BuildContext context) {
    final score = widget.score;
    return ColoredBox(
      color: Night.sky.withValues(alpha: 0.72),
      child: Stack(children: [
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Stack(
                  alignment: Alignment.topCenter,
                  clipBehavior: Clip.none,
                  children: [
                    if (score > 0) const Positioned(top: -92, child: _Rays()),
                    Padding(
                      padding:
                          const EdgeInsets.only(top: _medal * 0.6, bottom: 12),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, child) => Opacity(
                            opacity: v,
                            child: Transform.translate(
                                offset: Offset(0, 60 * (1 - v)), child: child)),
                        child: _card(context),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: const Interval(0.25, 1, curve: Curves.elasticOut),
                      builder: (context, v, child) => Transform.rotate(
                          angle: (1 - v) * -0.8,
                          child: Transform.scale(scale: v, child: child)),
                      child: CustomPaint(
                          size: const Size.square(_medal),
                          painter: _MedalPainter(shines: score > 0)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ParticleField(key: _fieldKey),
      ]),
    );
  }

  Widget _card(BuildContext context) {
    final s = S.of(context);
    final review = widget.review;
    return Container(
      decoration: glass(edge: Night.star, radius: 32).copyWith(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF32378F), Night.panel],
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x99060824), blurRadius: 40, offset: Offset(0, 16)),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, _medal * 0.4 + 14, 20, 14),
          children: [
            Text(widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 24, height: 1.4, fontWeight: FontWeight.w800)),
            if (widget.subtitle != null)
              Text(widget.subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: Night.soft)),
            _score(),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                GlassPill(
                  icon: Icons.emoji_events_rounded,
                  color: widget.isBest ? Night.star : Night.soft,
                  child: Text(
                      widget.isBest ? s.newBest : s.bestLabel(widget.best)),
                ),
                GlassPill(
                  icon: Icons.bolt_rounded,
                  color: const Color(0xFF8CEBD2),
                  child: Text(s.xpEarned(widget.xp)),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (review.isEmpty)
              Text(s.noMistakes,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700))
            else
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
                decoration: BoxDecoration(
                    color: const Color(0x660B0D2C),
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.wordsToReview,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Night.soft)),
                      for (final (w, m) in review) _row(context, w, m),
                    ]),
              ),
            const SizedBox(height: 18),
            FilledButton(
              style: gameButton(),
              onPressed: widget.onReplay,
              child: Text(s.playAgain),
            ),
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46)),
              onPressed: widget.onExit,
              child: Text(s.exit),
            ),
          ],
        ),
      ),
    );
  }

  /// Counts up from zero, but not when it is a part of a total: 3/10 on the
  /// way to 9/10 would read as the result.
  Widget _score() => TweenAnimationBuilder<double>(
        tween: Tween(
            begin: widget.total == null ? 0 : widget.score.toDouble(),
            end: widget.score.toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: const Interval(0.2, 1, curve: Curves.easeOutCubic),
        builder: (context, v, _) => ShaderMask(
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF3C9), Night.star, Color(0xFFFFB648)],
            stops: [0.15, 0.55, 0.9],
          ).createShader(rect),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
                widget.total == null
                    ? '${v.round()}'
                    : '${v.round()}/${widget.total}',
                maxLines: 1,
                style: const TextStyle(
                    fontSize: 68,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ),
        ),
      );

  Widget _row(BuildContext context, String word, String meaning) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => openWord(context, word),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            const StarDot(Memory.learning, size: 10),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(TextSpan(
                  text: '$word  ',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                  children: [
                    TextSpan(
                        text: meaning,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: Night.soft)),
                  ])),
            ),
            const Icon(Icons.chevron_right_rounded, color: Night.soft),
          ]),
        ),
      );
}

/// Beams of light that turn slowly behind the medal.
class _Rays extends StatelessWidget {
  const _Rays();

  @override
  Widget build(BuildContext context) => Loop(
        period: const Duration(seconds: 24),
        builder: (context, clock) => RotationTransition(
          turns: clock,
          child: const CustomPaint(
              size: Size.square(300), painter: _RaysPainter()),
        ),
      );
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    drawGlow(canvas, c, r * 0.8, Night.star.withValues(alpha: 0.4));
    final paint = Paint()
      ..shader = RadialGradient(colors: [
        Night.star.withValues(alpha: 0.42),
        Night.star.withValues(alpha: 0),
      ]).createShader(Rect.fromCircle(center: c, radius: r));
    const beams = 12;
    for (var i = 0; i < beams; i++) {
      final a = i * 2 * pi / beams;
      final wide = i.isEven ? 0.13 : 0.07;
      canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(c.dx + cos(a - wide) * r, c.dy + sin(a - wide) * r)
            ..lineTo(c.dx + cos(a + wide) * r, c.dy + sin(a + wide) * r)
            ..close(),
          paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => false;
}

/// A large star, gold when any point was scored.
class _MedalPainter extends CustomPainter {
  const _MedalPainter({required this.shines});
  final bool shines;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final color = shines ? Night.star : const Color(0xFF8F95DE);
    canvas.drawPath(starPath(c.translate(0, r * 0.11), r * 0.96),
        Paint()..color = sideOf(color));
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawPath(
        starPath(c, r * 0.96),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, Colors.white, 0.75)!,
              color,
              Color.lerp(color, const Color(0xFFF08A2C), shines ? 0.5 : 0)!,
            ],
          ).createShader(rect));
    canvas.drawPath(starPath(c.translate(0, r * 0.03), r * 0.62),
        Paint()..color = Colors.white.withValues(alpha: 0.28));
    canvas.drawPath(sparklePath(c + Offset(-r * 0.3, -r * 0.28), r * 0.17, 0.2),
        Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.shines != shines;
}

/// Big animated "3, 2, 1, Go!" countdown. Calls [onDone] at the end.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3200))
    ..forward().whenComplete(() => widget.onDone());

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value * 4;
          final step = v.floor().clamp(0, 3);
          final local = (v - step).clamp(0.0, 1.0);
          final label = step < 3 ? '${3 - step}' : s.go;
          final scale = 0.5 + Curves.elasticOut.transform(local) * 0.5;
          return Center(
            child: CustomPaint(
              painter: _CountdownPainter(local, last: step == 3),
              child: SizedBox.square(
                dimension: 220,
                child: Center(
                  child: Opacity(
                    opacity: (1 - local * local * 0.8).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: scale,
                      child: Text(label,
                          style: TextStyle(
                            fontFamily: 'LINESeedSansTH',
                            fontSize: 108,
                            fontWeight: FontWeight.w800,
                            color: step == 3 ? Night.star : Colors.white,
                            shadows: const [
                              Shadow(blurRadius: 28, color: Color(0xCCFFD66B)),
                            ],
                          )),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A ring that runs around each number and flies out at the end.
class _CountdownPainter extends CustomPainter {
  const _CountdownPainter(this.t, {required this.last});
  final double t;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 * (last ? 1 + t * 0.7 : 1);
    drawGlow(canvas, c, r * 1.3,
        Night.star.withValues(alpha: 0.28 * (last ? 1 - t : 1)));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 6;
    if (last) {
      canvas.drawCircle(
          c, r, ring..color = Night.star.withValues(alpha: 1 - t));
      return;
    }
    canvas.drawCircle(c, r, ring..color = Colors.white.withValues(alpha: 0.14));
    final rect = Rect.fromCircle(center: c, radius: r);
    final sweep = (1 - t) * pi * 2;
    canvas.drawArc(rect, -pi / 2, sweep, false, ring..color = Night.star);
    final tip = c + Offset(cos(sweep - pi / 2), sin(sweep - pi / 2)) * r;
    canvas.drawPath(
        sparklePath(tip, 15, 0.24), Paint()..color = const Color(0xFFFFF3C9));
  }

  @override
  bool shouldRepaint(_CountdownPainter old) => old.t != t || old.last != last;
}
