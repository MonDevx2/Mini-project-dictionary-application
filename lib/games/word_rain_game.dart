import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/tts.dart';
import '../data/models.dart';
import 'game_fx.dart';
import 'game_over_sheet.dart';
import 'word_pool.dart';

class _Bubble {
  _Bubble({
    required this.text,
    required this.correct,
    required this.x,
    required this.delay,
    required this.hue,
  });
  final String text;
  final bool correct;
  final double x; // 0..1 lane centre
  double delay; // seconds before it starts falling
  final double hue;
  double y = 0;
  double age = 0; // seconds since it appeared
  double wobble = Random().nextDouble() * pi * 2;
  double? popAge; // set when popped (correct)
  double? failAge; // set when it drops away
  bool wrongTap = false;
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

enum _Phase { loading, countdown, playing, paused, over }

/// Arcade game: Thai meanings fall as bubbles; tap the one that matches the
/// English word before it reaches the ground.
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
  static const _maxLives = 3;

  final _rnd = Random();
  final _fieldKey = GlobalKey<ParticleFieldState>();
  final _shakeKey = GlobalKey<ShakerState>();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  late WordPool _pool;
  _Phase _phase = _Phase.loading;
  WordHit? _target;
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
    });
    _pool = WordPool(maxLen: 10, maxMeaning: 16);
    await _pool.load(AppScope.read(context).favorites);
    await _nextRound();
    if (mounted) setState(() => _phase = _Phase.countdown);
  }

  static const _spawnY = 96.0;

  double get _speed => 72 + _level * 12.0;

  Future<void> _nextRound() async {
    final target = await _pool.next();
    if (!mounted) return;
    final options = [
      target.preview,
      ..._pool.distractors(target.preview, _level >= 4 ? 3 : 2)
    ]..shuffle(_rnd);
    final lanes = List.generate(options.length, (i) => i)..shuffle(_rnd);
    final n = options.length;
    setState(() {
      _target = target;
      _roundDone = false;
      _bubbles
        ..removeWhere((b) => b.popAge == null && b.failAge == null)
        ..addAll([
          for (var i = 0; i < n; i++)
            _Bubble(
              text: options[i],
              correct: options[i] == target.preview,
              x: (lanes[i] + 0.5) / n,
              delay: i * 1.0 + _rnd.nextDouble() * 0.2,
              hue: (200 + _rnd.nextDouble() * 120) % 360,
            ),
        ]);
    });
  }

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
      if (b.correct && !_roundDone && b.y > ground) _miss(b);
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
      HapticFeedback.lightImpact();
      _roundDone = true;
      _combo++;
      _correctCount++;
      final pts = 10 + (_combo - 1) * 2 + _level;
      _score += pts;
      b.popAge = 0;
      _fieldKey.currentState?.burst(c, count: 30 + min(_combo * 3, 30));
      _floats.add(_FloatText('+$pts', c, Colors.amberAccent));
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
      b.failAge = 0;
      b.wrongTap = true;
      _combo = 0;
      _floats.add(_FloatText('-1', c, Colors.redAccent));
      _shakeKey.currentState?.shake();
      _loseLife();
    }
  }

  void _miss(_Bubble b) {
    _roundDone = true;
    _combo = 0;
    b.failAge = 0;
    _floats.add(_FloatText(b.text, _center(b), Colors.white));
    _shakeKey.currentState?.shake();
    HapticFeedback.mediumImpact();
    _loseLife();
    if (_phase != _Phase.over) {
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted && _phase != _Phase.over) _nextRound();
      });
    }
  }

  void _loseLife() {
    final t = _target;
    if (t != null && !_missed.any((m) => m.$1 == t.word)) {
      _missed.add((t.word, t.preview));
    }
    _lives--;
    if (_lives <= 0) _gameOver();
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
    if (t != null) {
      Tts.instance.speak(t.word, rate: AppScope.read(context).speechRate);
    }
  }

  void _togglePause() {
    setState(() {
      _phase = _phase == _Phase.paused ? _Phase.playing : _Phase.paused;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: AnimatedBlobBackground(
        stars: true,
        colors: const [Color(0xFF1A1B4B), Color(0xFF5B3FD9), Color(0xFF0F7FAF)],
        child: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            _size = c.biggest;
            return Shaker(
              key: _shakeKey,
              child: Stack(children: [
                _Ground(height: _groundH),
                for (final b in _bubbles) _bubbleWidget(b),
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
                if (_phase == _Phase.over)
                  Container(
                    color: Colors.black45,
                    child: GameOverCard(
                      title: s.gameOver,
                      score: _score,
                      best: AppScope.read(context).bestScore(WordRainGame.id),
                      isBest: _isBest,
                      xp: _xp,
                      review: _missed,
                      onReplay: _start,
                      onExit: () => Navigator.pop(context),
                    ),
                  ),
              ]),
            );
          }),
        ),
      ),
    );
  }

  Widget _hud(BuildContext context, S s) {
    final t = _target;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
          child: Row(children: [
            IconButton(
              color: Colors.white,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.pop(context),
            ),
            for (var i = 0; i < _maxLives; i++)
              AnimatedScale(
                scale: i < _lives ? 1 : 0.7,
                duration: const Duration(milliseconds: 300),
                curve: Curves.elasticOut,
                child: Icon(
                  i < _lives
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: i < _lives ? const Color(0xFFFF5C8A) : Colors.white38,
                ),
              ),
            const Spacer(),
            if (_combo >= 2)
              TweenAnimationBuilder<double>(
                key: ValueKey(_combo),
                tween: Tween(begin: 1.6, end: 1),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                builder: (context, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('x$_combo',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: Colors.black87)),
                ),
              ),
            Text('Lv $_level  ', style: const TextStyle(color: Colors.white70)),
            AnimatedCount(_score,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800)),
            if (_phase == _Phase.playing || _phase == _Phase.paused)
              IconButton(
                color: Colors.white,
                icon: Icon(_phase == _Phase.paused
                    ? Icons.play_arrow_rounded
                    : Icons.pause_rounded),
                onPressed: _togglePause,
              ),
          ]),
        ),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, a) => ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: t == null
              ? const SizedBox(height: 64)
              : Container(
                  key: ValueKey(t.word),
                  padding: const EdgeInsets.fromLTRB(22, 8, 8, 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(t.word,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w700)),
                    IconButton(
                      color: Colors.white,
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: () => Tts.instance.speak(t.word,
                          rate: AppScope.read(context).speechRate),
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
    final pop = b.popAge != null ? 1 + b.popAge! * 2 : appear;
    final color = b.wrongTap
        ? Colors.redAccent
        : HSLColor.fromAHSL(1, b.hue, 0.75, 0.6).toColor();
    return Positioned(
      left: c.dx - _bubbleSize / 2,
      top: c.dy - _bubbleSize / 2,
      child: Opacity(
        opacity: b.fade * (b.delay > 0 ? 0 : 1),
        child: Transform.scale(
          scale: pop,
          child: GestureDetector(
            onTapDown: (_) => _tap(b),
            child: Container(
              width: _bubbleSize,
              height: _bubbleSize,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.35, -0.45),
                  radius: 0.9,
                  colors: [
                    Colors.white.withValues(alpha: 0.85),
                    color.withValues(alpha: 0.9),
                    color.withValues(alpha: 0.55),
                  ],
                  stops: const [0, 0.35, 1],
                ),
                border: Border.all(color: Colors.white70, width: 2),
                boxShadow: [
                  BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 18,
                      spreadRadius: 1),
                ],
              ),
              child: Text(
                b.text,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF1B1446),
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  height: 1.2,
                ),
              ),
            ),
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
                shadows: const [Shadow(blurRadius: 8, color: Colors.black54)],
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
              color: Colors.amberAccent,
              shadows: [Shadow(blurRadius: 20, color: Colors.black54)],
            )),
      ),
    );
  }

  Widget _pauseOverlay(S s) {
    return Container(
      color: Colors.black54,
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
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    hill(12, 10, 0.5, const Color(0xFF3B2A9E));
    hill(28, 8, 2.3, const Color(0xFF241A6B));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
