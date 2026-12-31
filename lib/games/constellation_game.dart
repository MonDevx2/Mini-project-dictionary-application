import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
import 'game_art.dart';
import 'game_fx.dart';
import 'game_over_sheet.dart';
import 'game_sky.dart';
import 'game_ui.dart';
import 'star_round.dart';

enum _Phase { loading, playing, teach, complete, over }

/// Join the stars whose words mean the same as the one in the middle.
class ConstellationGame extends StatefulWidget {
  const ConstellationGame({super.key, this.word});
  static const id = 'constellation';

  /// Starts with this word's group.
  final String? word;

  @override
  State<ConstellationGame> createState() => _ConstellationGameState();
}

class _ConstellationGameState extends State<ConstellationGame> {
  static const _rounds = 5;

  /// Star positions around the hub, as parts of the play field.
  static const _spots = [
    Offset(0.20, 0.13),
    Offset(0.70, 0.07),
    Offset(0.84, 0.36),
    Offset(0.80, 0.77),
    Offset(0.32, 0.88),
    Offset(0.16, 0.54),
  ];
  static const _hubSpot = Offset(0.5, 0.42);

  final _fieldKey = GlobalKey<ParticleFieldState>();
  final _shakeKey = GlobalKey<ShakerState>();

  _Phase _phase = _Phase.loading;
  List<StarRound> _groups = [];
  int _index = 0;
  int _lives = GameBar.maxLives;
  int _score = 0;
  int _found = 0;
  bool _clean = true;
  RoundStar? _last;
  final _missed = <(String, String)>[];
  bool _isBest = false;
  int _xp = 0;

  StarRound get _round => _groups[_index];

  @override
  void initState() {
    super.initState();
    _start(first: widget.word);
  }

  @override
  void dispose() {
    Tts.instance.stop();
    super.dispose();
  }

  Future<void> _start({String? first}) async {
    setState(() => _phase = _Phase.loading);
    final groups =
        await StarRound.load(AppScope.read(context), _rounds, first: first);
    if (!mounted) return;
    setState(() {
      _groups = groups;
      _index = 0;
      _lives = GameBar.maxLives;
      _score = 0;
      _found = 0;
      _clean = true;
      _last = null;
      _missed.clear();
      _phase = _Phase.playing;
    });
  }

  void _tap(RoundStar star, Offset at) {
    if (_phase != _Phase.playing || star.tapped) return;
    final app = AppScope.read(context);
    setState(() {
      star.tapped = true;
      _last = star;
    });
    if (star.kind == StarKind.same) {
      HapticFeedback.lightImpact();
      _found++;
      _score += 10;
      _fieldKey.currentState?.burst(at,
          count: 26, colors: const [Night.star, Colors.white], ring: true);
      Tts.instance.speak(star.word, rate: app.speechRate);
      app.practised(star.word);
      if (_round.left > 0) return;
      if (_clean) {
        _score += 10;
        app.practised(_round.hub.word);
      }
      setState(() => _phase = _Phase.complete);
      return;
    }
    HapticFeedback.heavyImpact();
    _shakeKey.currentState?.shake();
    // The word that was taken for a synonym is the one to learn.
    final word = star.meaning == null ? _round.hub.word : star.word;
    final meaning = star.meaning ?? _round.hub.meaning;
    app.missed(word);
    if (!_missed.any((m) => m.$1 == word)) _missed.add((word, meaning));
    setState(() {
      _lives--;
      _clean = false;
      _phase = _Phase.teach;
    });
  }

  void _afterTeach() {
    if (_lives <= 0) return _finish();
    setState(() => _phase = _Phase.playing);
  }

  void _nextGroup() {
    if (_index == _groups.length - 1) return _finish();
    setState(() {
      _index++;
      _clean = true;
      _last = null;
      _phase = _Phase.playing;
    });
  }

  void _finish() {
    _xp = _score ~/ 2 + _found;
    _isBest = AppScope.read(context)
        .finishGame(ConstellationGame.id, _score, xpEarned: _xp);
    setState(() => _phase = _Phase.over);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return GameScaffold(
      look: GameLook.stars,
      scenery: Scenery.mountains,
      child: Stack(children: [
        SafeArea(
          child: _groups.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  GameBar(
                    lives: _lives,
                    middle: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(s.starRound(_index + 1, _groups.length),
                          style:
                              const TextStyle(fontSize: 14, color: Night.soft)),
                    ),
                    score: _score,
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text.rich(
                      TextSpan(text: s.starPrompt, children: [
                        TextSpan(
                            text: _round.hub.word,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Night.star)),
                      ]),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Shaker(key: _shakeKey, child: _field()),
                  ),
                  // Room for the card, so that the stars stay put when it opens.
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 208),
                    child: Align(
                        alignment: Alignment.bottomCenter,
                        heightFactor: 1,
                        child: _panel(s)),
                  ),
                ]),
        ),
        ParticleField(key: _fieldKey),
        if (_phase == _Phase.over)
          GameOverCard(
            title: _lives > 0 ? s.quizDone : s.gameOver,
            score: _score,
            best: AppScope.read(context).bestScore(ConstellationGame.id),
            isBest: _isBest,
            xp: _xp,
            review: _missed,
            onReplay: _start,
            onExit: () => Navigator.pop(context),
          ),
      ]),
    );
  }

  Widget _field() {
    final round = _round;
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      final width = min(size.width * 0.36, 150.0);
      // Everything shrinks on a low field, so that the words stay apart.
      final k = (size.height / 420).clamp(0.62, 1.0);
      Offset at(Offset spot) => Offset(
          (spot.dx * size.width).clamp(width / 2, size.width - width / 2),
          spot.dy * (size.height - 60 * k) + 20 * k);
      final hub = at(_hubSpot);
      final done = round.stars.where((s) => s.tapped).toList();
      final found = [
        for (final (i, star) in round.stars.indexed)
          if (star.kind == StarKind.same) at(_spots[i])
      ];
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: k < 1 ? 1 : double.infinity,
        child: Stack(children: [
          Positioned.fill(
            child: CustomPaint(
                painter: _OrbitPainter(hub, [
              Size(size.width * 0.52, size.height * 0.42),
              Size(size.width * 0.86, size.height * 0.76),
            ])),
          ),
          // The finished group closes into one figure.
          if (_phase == _Phase.complete)
            for (final (i, from) in found.indexed)
              Positioned.fill(
                key: ValueKey('edge-$_index-$i'),
                child: _GrowingLine(
                  from: from,
                  to: found[(i + 1) % found.length],
                  color: const Color(0xFFC3B4FF),
                  dashed: true,
                ),
              ),
          for (final star in done)
            Positioned.fill(
              key: ValueKey('line-$_index-${star.word}'),
              child: _GrowingLine(
                from: hub,
                to: at(_spots[round.stars.indexOf(star)]),
                color: star.kind == StarKind.same ? Night.star : Night.coral,
                dashed: star.kind != StarKind.same,
              ),
            ),
          Positioned(
            left: hub.dx - 100,
            top: hub.dy - 44 * k,
            width: 200,
            child: Column(children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: (round.same.length - round.left).toDouble()),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutBack,
                builder: (context, lit, _) => Loop(
                  period: const Duration(seconds: 18),
                  builder: (context, clock) => CustomPaint(
                      size: Size.square(88 * k),
                      painter: _SunPainter(clock, lit)),
                ),
              ),
              _Label(round.hub.word,
                  size: 24 * k, weight: FontWeight.w800, edge: Night.star),
              SizedBox(height: 3 * k),
              _Label(round.hub.meaning,
                  size: max(12, 15 * k), color: Night.soft),
            ]),
          ),
          for (final (i, star) in round.stars.indexed)
            Positioned(
              key: ValueKey('star-$_index-${star.word}'),
              left: at(_spots[i]).dx - width / 2,
              top: at(_spots[i]).dy - 22 * k,
              width: width,
              child: FadeSlideIn(
                delay: Duration(milliseconds: 70 * i),
                offset: const Offset(0, 14),
                child: Semantics(
                  button: true,
                  label: star.word,
                  child: ExcludeSemantics(
                    child: Pressable(
                      onTap: () {
                        final stack = context.findRenderObject()! as RenderBox;
                        _tap(star, stack.localToGlobal(at(_spots[i])));
                      },
                      child: _starWidget(star, i, k),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
    });
  }

  Widget _starWidget(RoundStar star, int i, double k) {
    final color = !star.tapped
        ? const Color(0xFFDAD3FF)
        : star.kind == StarKind.same
            ? Night.star
            : Night.coral;
    return ColoredBox(
      color: Colors.transparent,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: star.tapped ? 1 : 0),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutBack,
          builder: (context, lit, _) => Loop(
            period: Duration(milliseconds: 2600 + i * 230),
            builder: (context, clock) => CustomPaint(
                size: Size.square(44 * k),
                painter: _StarPainter(clock, color, lit)),
          ),
        ),
        _Label(star.word,
            size: max(14, 18 * k),
            color: star.tapped ? color : Colors.white,
            edge: color),
        const SizedBox(height: 6),
      ]),
    );
  }

  Widget _panel(S s) {
    final round = _round;
    final star = _last;
    switch (_phase) {
      case _Phase.teach:
        final hub = round.hub;
        return TeachCard(
          key: ValueKey('teach-${star!.word}'),
          title: star.meaning == null
              ? star.word
              : s.means(star.word, star.meaning!),
          details: [
            star.kind == StarKind.opposite
                ? s.starOpposite(hub.word, hub.meaning)
                : s.starUnrelated(hub.word, hub.meaning),
          ],
          word: SpeakButton(star.word),
          button: _lives > 0 ? s.resume : s.finish,
          onNext: _afterTeach,
        );
      case _Phase.complete:
        return TeachCard(
          key: ValueKey('done-$_index'),
          right: true,
          title: s.starComplete(round.hub.word),
          details: [
            s.starCompleteHint(round.same.join(', '), round.hub.meaning)
          ],
          word: SpeakButton(round.hub.word),
          button: _index == _groups.length - 1 ? s.finish : s.nextGroup,
          onNext: _nextGroup,
        );
      default:
        final right = star != null && star.kind == StarKind.same;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: glass(edge: right ? Night.star : Colors.white),
            child: Column(children: [
              Text(right ? s.starRight(star.word) : s.starFind(round.left),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                  right
                      ? s.starRightHint(
                          round.hub.word, round.hub.meaning, round.left)
                      : s.starFindHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: Night.soft)),
            ]),
          ),
        );
    }
  }
}

/// Text on a dark pill, so that lines passing behind do not cross it.
class _Label extends StatelessWidget {
  const _Label(this.text,
      {required this.size,
      this.weight = FontWeight.w700,
      this.color = Colors.white,
      this.edge});
  final String text;
  final double size;
  final FontWeight weight;
  final Color color;
  final Color? edge;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 1),
        decoration: BoxDecoration(
          color: const Color(0xD90F1036),
          borderRadius: BorderRadius.circular(size),
          border: Border.all(
              color: (edge ?? Colors.white)
                  .withValues(alpha: edge == null ? 0.1 : 0.45)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text,
              maxLines: 1,
              style: TextStyle(
                  fontSize: size,
                  height: 1.35,
                  fontWeight: weight,
                  color: color)),
        ),
      );
}

/// A line that is drawn from one star to another, with a light running along
/// it once it is there.
class _GrowingLine extends StatelessWidget {
  const _GrowingLine(
      {required this.from,
      required this.to,
      required this.color,
      required this.dashed});
  final Offset from;
  final Offset to;
  final Color color;
  final bool dashed;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.05, end: 1),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Loop(
          period: const Duration(milliseconds: 2600),
          builder: (context, clock) => CustomPaint(
              painter: _LinePainter(clock, from, Offset.lerp(from, to, v)!,
                  color, dashed, v == 1)),
        ),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(
      this.clock, this.from, this.to, this.color, this.dashed, this.there)
      : super(repaint: clock);
  final Animation<double> clock;
  final Offset from;
  final Offset to;
  final Color color;
  final bool dashed;
  final bool there;

  @override
  void paint(Canvas canvas, Size size) {
    if (dashed) {
      return drawStarLine(canvas, from, to, color, dashed: true, width: 2.5);
    }
    drawStarLine(canvas, from, to, color.withValues(alpha: 0.14), width: 14);
    drawStarLine(canvas, from, to, color.withValues(alpha: 0.28), width: 7);
    drawStarLine(canvas, from, to, Color.lerp(color, Colors.white, 0.35)!,
        width: 2.5);
    if (!there) return;
    final t = clock.value;
    final light = sin(t * pi);
    drawGlow(canvas, Offset.lerp(from, to, t)!, 13,
        Colors.white.withValues(alpha: 0.9 * light));
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.to != to || old.color != color || old.there != there;
}

/// Faint paths around the word in the middle.
class _OrbitPainter extends CustomPainter {
  const _OrbitPainter(this.centre, this.orbits);
  final Offset centre;
  final List<Size> orbits;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = GameLook.stars.accent.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4;
    for (final o in orbits) {
      final rect =
          Rect.fromCenter(center: centre, width: o.width, height: o.height);
      final dashes = (o.width + o.height) ~/ 14;
      for (var i = 0; i < dashes; i++) {
        canvas.drawArc(
            rect, i * 2 * pi / dashes, 0.7 * pi / dashes, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.centre != centre;
}

/// The word in the middle: a sun that grows brighter with every star found.
class _SunPainter extends CustomPainter {
  _SunPainter(this.clock, this.lit) : super(repaint: clock);
  final Animation<double> clock;
  final double lit;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 88);
    const c = Offset(44, 44);
    final turn = clock.value * pi * 2;
    final breath = sin(turn * 5);
    drawGlow(canvas, c, 58 + 12 * lit + 3 * breath,
        Night.star.withValues(alpha: (0.4 + 0.1 * lit).clamp(0.0, 1.0)));
    final ray = Paint()
      ..color = Night.star.withValues(alpha: 0.85)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final way = Offset(cos(turn + i * pi / 6), sin(turn + i * pi / 6));
      final long = (i.isEven ? 7 : 3.5) + 1.8 * lit + breath;
      canvas.drawLine(c + way * 27, c + way * (27 + long), ray);
    }
    drawOrb(canvas, c, 21, Night.star);
  }

  @override
  bool shouldRepaint(_SunPainter old) => old.lit != lit;
}

/// A star that twinkles until it is tapped, then stays bright.
class _StarPainter extends CustomPainter {
  _StarPainter(this.clock, this.color, this.lit) : super(repaint: clock);
  final Animation<double> clock;
  final Color color;
  final double lit;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 44);
    const c = Offset(22, 22);
    final v = 0.5 + 0.5 * sin(clock.value * pi * 2);
    drawGlow(canvas, c, 20 + 14 * lit + 4 * v,
        color.withValues(alpha: (0.35 + 0.15 * v + 0.3 * lit).clamp(0.0, 1.0)));
    canvas.drawPath(sparklePath(c, 13 + 2 * v + 6 * lit, 0.2),
        Paint()..color = Color.lerp(color, Colors.white, 0.3)!);
    canvas.drawCircle(c, 4.5 + 2 * lit, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.lit != lit || old.color != color;
}
