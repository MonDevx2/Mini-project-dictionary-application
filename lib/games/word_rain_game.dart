import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../data/word_lists.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
import 'game_fx.dart';
import 'game_over_sheet.dart';
import 'word_pool.dart';

class _Bubble {
  _Bubble({
    required this.word,
    required this.correct,
    required this.x,
    required this.delay,
  });
  final GameWord word;
  final bool correct;
  final double x; // 0..1 lane centre
  double delay; // seconds before it starts falling
  double y = 0;
  double age = 0; // seconds since it appeared
  double wobble = Random().nextDouble() * pi * 2;
  double? popAge; // set when popped (correct)
  double? failAge; // set when it drops away
  double get fade => popAge != null
      ? (1 - popAge! / 0.3).clamp(0.0, 1.0)
      : failAge != null
          ? (1 - failAge! / 0.6).clamp(0.0, 1.0)
          : 1;
}

class _FloatText {
  _FloatText(this.text, this.pos, this.color);
  final String text;
  final Offset pos;
  final Color color;
  double age = 0;
}

enum _Phase { loading, countdown, playing, paused, teach, over }

/// Arcade game: Thai meanings fall as bubbles; tap the one that matches the
/// English word before it reaches the ground. A mistake stops the rain and
/// shows the answer, and the word comes back later in the game.
class WordRainGame extends StatefulWidget {
  const WordRainGame({super.key});
  static const id = 'rain';

  @override
  State<WordRainGame> createState() => _WordRainGameState();
}

class _WordRainGameState extends State<WordRainGame>
    with SingleTickerProviderStateMixin {
  static const _bubbleSize = 106.0;
  static const _groundH = 70.0;
  static const _tailH = 48.0;
  static const _maxLives = GameBar.maxLives;

  final _rnd = Random();
  final _fieldKey = GlobalKey<ParticleFieldState>();
  final _shakeKey = GlobalKey<ShakerState>();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  late WordPool _pool;
  _Phase _phase = _Phase.loading;
  GameWord? _target;
  _Bubble? _wrong; // the bubble tapped by mistake, while its answer is shown
  final _bubbles = <_Bubble>[];
  final _floats = <_FloatText>[];
  final _missed = <(String, String)>[];
  Size _size = Size.zero;

  int _score = 0;
  int _lives = _maxLives;
  int _combo = 0;
  int _correctCount = 0;
  int _level = 1;
  bool _roundDone = false;
  bool _isBest = false;
  int _xp = 0;
  String? _banner;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    Tts.instance.stop();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _phase = _Phase.loading;
      _score = 0;
      _lives = _maxLives;
      _combo = 0;
      _correctCount = 0;
      _level = 1;
      _bubbles.clear();
      _floats.clear();
      _missed.clear();
      _target = null;
      _wrong = null;
    });
    _pool =
        await WordPool.load(AppScope.read(context), maxLen: 10, maxMeaning: 16);
    await _nextRound();
    if (mounted) setState(() => _phase = _Phase.countdown);
  }

  static const _spawnY = 124.0;

  double get _speed => 72 + _level * 12.0;

  Future<void> _nextRound() async {
    final target = _pool.next();
    final options = [
      target,
      ...await _pool.wrongAnswers(target, _level >= 4 ? 3 : 2),
    ]..shuffle(_rnd);
    if (!mounted) return;
    final lanes = List.generate(options.length, (i) => i)..shuffle(_rnd);
    final n = options.length;
    setState(() {
      _target = target;
      _wrong = null;
      _roundDone = false;
      _bubbles
        ..removeWhere((b) => b.popAge == null && b.failAge == null)
        ..addAll([
          for (var i = 0; i < n; i++)
            _Bubble(
              word: options[i],
              correct: options[i] == target,
              x: (lanes[i] + 0.5) / n,
              delay: i * 1.0 + _rnd.nextDouble() * 0.2,
            ),
        ]);
    });
    if (_phase == _Phase.playing) _speak(target.word);
  }

  void _speak(String word) =>
      Tts.instance.speak(word, rate: AppScope.read(context).speechRate);

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_phase != _Phase.playing) return;
    final ground = _size.height - _groundH - _bubbleSize * 0.6;

    for (final b in _bubbles) {
      if (b.popAge != null) {
        b.popAge = b.popAge! + dt;
        continue;
      }
      if (b.failAge != null) {
        b.failAge = b.failAge! + dt;
        b.y += _speed * 3 * dt;
        continue;
      }
      if (b.delay > 0) {
        b.delay -= dt;
        b.y = _spawnY;
        continue;
      }
      b.age += dt;
      b.y += _speed * dt;
      b.wobble += dt * 2;
      if (b.correct && !_roundDone && b.y > ground) {
        HapticFeedback.mediumImpact();
        _teach();
        return;
      }
    }
    _bubbles.removeWhere((b) => b.fade <= 0 || b.y > _size.height + 40);
    for (final f in _floats) {
      f.age += dt;
    }
    _floats.removeWhere((f) => f.age > 1);
    setState(() {});
  }

  Offset _center(_Bubble b) {
    final w = _size.width - _bubbleSize;
    final dx = sin(b.wobble) * 10;
    return Offset(_bubbleSize / 2 + b.x * w + dx, b.y + _bubbleSize / 2);
  }

  void _tap(_Bubble b) {
    if (_phase != _Phase.playing || _roundDone) return;
    if (b.popAge != null || b.failAge != null || b.delay > 0) return;
    final c = _center(b);
    if (b.correct) {
      AppScope.read(context).practised(b.word.word);
      HapticFeedback.lightImpact();
      _roundDone = true;
      _combo++;
      _correctCount++;
      final pts = 10 + (_combo - 1) * 2 + _level;
      _score += pts;
      b.popAge = 0;
      _fieldKey.currentState?.burst(c, count: 30 + min(_combo * 3, 30));
      _floats.add(_FloatText('+$pts', c, Night.star));
      for (final o in _bubbles) {
        if (o != b && o.popAge == null && o.failAge == null) o.failAge = 0.2;
      }
      if (_correctCount % 5 == 0) {
        _level++;
        _showBanner(S.of(context).levelUp(_level));
      }
      Future.delayed(const Duration(milliseconds: 450), () {
        if (mounted && _phase != _Phase.over) _nextRound();
      });
    } else {
      HapticFeedback.heavyImpact();
      _teach(wrong: b);
    }
  }

  /// Stops the rain to show what the word means.
  void _teach({_Bubble? wrong}) {
    final t = _target!;
    AppScope.read(context).missed(t.word);
    if (!_missed.any((m) => m.$1 == t.word)) _missed.add((t.word, t.meaning));
    _shakeKey.currentState?.shake();
    setState(() {
      _roundDone = true;
      _wrong = wrong;
      _combo = 0;
      _lives--;
      if (_lives > 0) _pool.askAgain(t);
      _phase = _Phase.teach;
    });
  }

  /// How far the stars move up so that the card does not cover the answer.
  double get _lift {
    if (_phase != _Phase.teach) return 0;
    final low = [
      for (final b in _bubbles)
        if (b.correct || b == _wrong) b.y
    ].fold(0.0, max);
    return max(0, low + _bubbleSize + 250 - _size.height);
  }

  void _afterTeach() {
    if (_lives <= 0) return _gameOver();
    setState(() {
      _bubbles.clear();
      _phase = _Phase.playing;
    });
    _nextRound();
  }

  void _gameOver() {
    _xp = (_score / 2).round() + _correctCount * 2;
    _isBest = AppScope.read(context)
        .finishGame(WordRainGame.id, _score, xpEarned: _xp);
    setState(() => _phase = _Phase.over);
    if (_isBest) {
      Future.delayed(const Duration(milliseconds: 300), () {
        _fieldKey.currentState?.burst(Offset(_size.width / 2, _size.height / 3),
            count: 80, confetti: true, speed: 520);
      });
    }
  }

  void _showBanner(String text) {
    setState(() => _banner = text);
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  void _beginPlaying() {
    setState(() => _phase = _Phase.playing);
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
    final t = _target;
    if (t != null) _speak(t.word);
  }

  void _togglePause() {
    setState(() {
      _phase = _phase == _Phase.paused ? _Phase.playing : _Phase.paused;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = _target;
    return NightScaffold(
      child: Stack(children: [
        const _Ground(height: _groundH),
        SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            _size = c.biggest;
            return Shaker(
              key: _shakeKey,
              child: Stack(children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: _lift),
                    duration: Duration(milliseconds: _lift == 0 ? 0 : 300),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, child) => Transform.translate(
                        offset: Offset(0, -v), child: child),
                    child: Stack(
                        clipBehavior: Clip.none,
                        children: [for (final b in _bubbles) _bubbleWidget(b)]),
                  ),
                ),
                for (final f in _floats) _floatWidget(f),
                ParticleField(key: _fieldKey),
                _hud(context, s),
                if (_banner != null) _bannerWidget(_banner!),
                if (_phase == _Phase.loading)
                  const Center(
                      child: CircularProgressIndicator(color: Colors.white)),
                if (_phase == _Phase.countdown)
                  Countdown(onDone: _beginPlaying),
                if (_phase == _Phase.paused) _pauseOverlay(s),
                if (_phase == _Phase.teach && t != null)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: TeachCard(
                      title: s.means(t.word, t.meaning),
                      details: [
                        _wrong == null
                            ? s.landedFirst
                            : s.isThe(_wrong!.word.meaning, _wrong!.word.word),
                      ],
                      note: _lives > 0 ? s.comesBack : null,
                      word: SpeakButton(t.word),
                      button: _lives > 0 ? s.resume : s.finish,
                      onNext: _afterTeach,
                    ),
                  ),
              ]),
            );
          }),
        ),
        if (_phase == _Phase.over)
          GameOverCard(
            title: s.gameOver,
            score: _score,
            best: AppScope.read(context).bestScore(WordRainGame.id),
            isBest: _isBest,
            xp: _xp,
            review: _missed,
            onReplay: _start,
            onExit: () => Navigator.pop(context),
          ),
      ]),
    );
  }

  Widget _hud(BuildContext context, S s) {
    final t = _target;
    final running = _phase == _Phase.playing || _phase == _Phase.paused;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: Column(children: [
        GameBar(
          lives: _lives,
          middle: _combo < 2
              ? null
              : Align(
                  alignment: Alignment.centerRight,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(_combo),
                    tween: Tween(begin: 1.6, end: 1),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutBack,
                    builder: (context, v, child) =>
                        Transform.scale(scale: v, child: child),
                    child: Text('x$_combo',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Night.star)),
                  ),
                ),
          score: AnimatedCount(_score,
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          action: IconButton(
            color: Colors.white,
            tooltip: s.paused,
            icon: Icon(_phase == _Phase.paused
                ? Icons.play_arrow_rounded
                : Icons.pause_rounded),
            onPressed: running ? _togglePause : null,
          ),
        ),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, a) => ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: t == null
              ? const SizedBox(height: 60)
              : Container(
                  key: ValueKey(t.word),
                  height: 60,
                  padding: const EdgeInsets.fromLTRB(26, 0, 8, 0),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(t.word,
                        style: const TextStyle(
                            color: Night.ink,
                            fontSize: 28,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: s.listen,
                      color: const Color(0xFF2F37A8),
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: () => _speak(t.word),
                    ),
                  ]),
                ),
        ),
      ]),
    );
  }

  Widget _bubbleWidget(_Bubble b) {
    final c = _center(b);
    final appear = Curves.easeOutBack.transform((b.age / 0.3).clamp(0.0, 1.0));
    final teach = _phase == _Phase.teach;
    final pop = b.popAge != null
        ? 1 + b.popAge! * 2
        : teach
            ? 1.0
            : appear;
    // While the answer is shown, the right star shines and the rest step back.
    final Color fill = b.popAge != null || (teach && b.correct)
        ? Night.star
        : teach && b == _wrong
            ? Night.coralPaper
            : Colors.white;
    final dim = teach && !b.correct && b != _wrong;
    return Positioned(
      left: c.dx - _bubbleSize / 2,
      top: c.dy - _bubbleSize / 2 - _tailH,
      child: Opacity(
        opacity: b.delay > 0 && !(teach && b.correct)
            ? 0
            : b.fade * (dim ? 0.35 : 1),
        child: Transform.scale(
          scale: pop,
          alignment: const Alignment(0, 0.4),
          child: GestureDetector(
            onTapDown: (_) => _tap(b),
            child: Column(children: [
              CustomPaint(
                  size: const Size(_bubbleSize, _tailH), painter: _Tail()),
              Container(
                width: _bubbleSize,
                height: _bubbleSize,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
                child: Text(
                  b.word.meaning,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: teach && b == _wrong ? Night.coralInk : Night.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    height: 1.3,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _floatWidget(_FloatText f) {
    return Positioned(
      left: f.pos.dx - 100,
      top: f.pos.dy - 30 - f.age * 70,
      width: 200,
      child: IgnorePointer(
        child: Opacity(
          opacity: (1 - f.age).clamp(0.0, 1.0),
          child: Text(f.text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: f.color,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                shadows: const [Shadow(blurRadius: 8, color: Night.sky)],
              )),
        ),
      ),
    );
  }

  Widget _bannerWidget(String text) {
    return Center(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(text),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: Curves.elasticOut,
        builder: (context, v, child) => Transform.scale(scale: v, child: child),
        child: Text(text,
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w800,
              color: Night.star,
              shadows: [Shadow(blurRadius: 20, color: Night.sky)],
            )),
      ),
    );
  }

  Widget _pauseOverlay(S s) {
    return Container(
      color: Night.sky.withValues(alpha: 0.8),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(s.paused,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _togglePause,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(s.resume),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.exit, style: const TextStyle(color: Colors.white70)),
        ),
      ]),
    );
  }
}

/// The three short streaks a falling star leaves behind.
class _Tail extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Night.line
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    void streak(double x, double top, double bottom) => canvas.drawLine(
        Offset(size.width * x, size.height * top),
        Offset(size.width * x, size.height * bottom),
        paint);
    streak(0.32, 0.45, 0.88);
    streak(0.5, 0.05, 0.8);
    streak(0.68, 0.3, 0.88);
  }

  @override
  bool shouldRepaint(_Tail old) => false;
}

/// Rolling hills at the bottom of the play field.
class _Ground extends StatelessWidget {
  const _Ground({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: height + 30,
      child: CustomPaint(painter: _HillPainter()),
    );
  }
}

class _HillPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void hill(double top, double amp, double phase, Color color) {
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 8) {
        path.lineTo(x, top + sin(x / size.width * pi * 2 + phase) * amp);
      }
      path
        ..lineTo(size.width, top + sin(pi * 2 + phase) * amp)
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    hill(12, 10, 0.5, Night.raised);
    hill(28, 8, 2.3, Night.panel);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
