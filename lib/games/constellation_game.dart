import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
import 'game_fx.dart';
import 'game_over_sheet.dart';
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
      _fieldKey.currentState
          ?.burst(at, count: 18, colors: const [Night.star, Colors.white]);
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
    return NightScaffold(
      child: Stack(children: [
        SafeArea(
          child: _groups.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  GameBar(
                    lives: _lives,
                    middle: Text(s.starRound(_index + 1, _groups.length),
                        textAlign: TextAlign.end,
                        style:
                            const TextStyle(fontSize: 14, color: Night.soft)),
                    score: AnimatedCount(_score,
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w800)),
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
      Offset at(Offset spot) => Offset(
          (spot.dx * size.width).clamp(width / 2, size.width - width / 2),
          spot.dy * (size.height - 60) + 20);
      final hub = at(_hubSpot);
      final done = round.stars.where((s) => s.tapped).toList();
      return Stack(children: [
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
          top: hub.dy - 34,
          width: 200,
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Night.star.withValues(
                    alpha: 0.12 + 0.08 * (round.same.length - round.left)),
              ),
              child: Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Night.star),
              ),
            ),
            _Label(round.hub.word, size: 24, weight: FontWeight.w800),
            _Label(round.hub.meaning, size: 15, color: Night.soft),
          ]),
        ),
        for (final (i, star) in round.stars.indexed)
          Positioned(
            left: at(_spots[i]).dx - width / 2,
            top: at(_spots[i]).dy - 20,
            width: width,
            child: Semantics(
              button: true,
              label: star.word,
              child: ExcludeSemantics(
                child: Pressable(
                  onTap: () {
                    final stack = context.findRenderObject()! as RenderBox;
                    _tap(star, stack.localToGlobal(at(_spots[i])));
                  },
                  child: _starWidget(star),
                ),
              ),
            ),
          ),
      ]);
    });
  }

  Widget _starWidget(RoundStar star) {
    final (Color fill, Color text) = !star.tapped
        ? (Night.sky, Colors.white)
        : star.kind == StarKind.same
            ? (Night.star, Night.star)
            : (Night.coral, Night.coral);
    return ColoredBox(
      color: Colors.transparent,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox.square(
          dimension: 40,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: star.tapped ? 20 : 18,
              height: star.tapped ? 20 : 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                border: Border.all(
                    color: star.tapped ? fill : Night.soft, width: 2),
                boxShadow: [
                  if (star.tapped)
                    BoxShadow(
                        color: fill.withValues(alpha: 0.35), spreadRadius: 9),
                ],
              ),
            ),
          ),
        ),
        _Label(star.word, size: 18, color: text),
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
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(children: [
            Text(right ? s.starRight(star.word) : s.starFind(round.left),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(
                right
                    ? s.starRightHint(
                        round.hub.word, round.hub.meaning, round.left)
                    : s.starFindHint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: Night.soft)),
          ]),
        );
    }
  }
}

/// Text on a patch of sky, so that lines passing behind do not cross it.
class _Label extends StatelessWidget {
  const _Label(this.text,
      {required this.size,
      this.weight = FontWeight.w700,
      this.color = Colors.white});
  final String text;
  final double size;
  final FontWeight weight;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
            color: Night.sky, borderRadius: BorderRadius.circular(8)),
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

/// A line that is drawn from the hub out to a star.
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
        builder: (context, v, _) => CustomPaint(
            painter:
                _LinePainter(from, Offset.lerp(from, to, v)!, color, dashed)),
      );
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.from, this.to, this.color, this.dashed);
  final Offset from;
  final Offset to;
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) =>
      drawStarLine(canvas, from, to, color, dashed: dashed, width: 2.5);

  @override
  bool shouldRepaint(_LinePainter old) => old.to != to || old.color != color;
}
