import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/hearing.dart';
import '../core/pronunciation.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../data/word_lists.dart';
import '../widgets/common.dart';
import 'game_art.dart';
import 'game_fx.dart';
import 'game_over_sheet.dart';
import 'game_sky.dart';
import 'game_ui.dart';
import 'word_pool.dart';

enum _Phase { loading, ready, listening, judged, over }

/// Say the word on screen and see how clear it was.
class SpeakGame extends StatefulWidget {
  const SpeakGame({super.key});
  static const id = 'speak';

  @override
  State<SpeakGame> createState() => _SpeakGameState();
}

class _SpeakGameState extends State<SpeakGame> {
  static const _words = 8;

  /// From this score on, a word counts as said well.
  static const _good = 0.8;

  final _fieldKey = GlobalKey<ParticleFieldState>();

  late WordPool _pool;
  _Phase _phase = _Phase.loading;
  GameWord? _target;
  Verdict? _verdict;
  Deaf? _deaf;
  int _index = 0;

  /// The best score of each word so far.
  final _scores = <double>[];
  final _unclear = <(String, String)>[];
  bool _isBest = false;
  int _xp = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    Hearing.instance.stop();
    Tts.instance.stop();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _phase = _Phase.loading);
    _pool =
        await WordPool.load(AppScope.read(context), maxLen: 12, maxMeaning: 30);
    if (!mounted) return;
    _index = 0;
    _scores.clear();
    _unclear.clear();
    _ask();
  }

  void _ask() => setState(() {
        _target = _pool.next();
        _scores.add(0);
        _verdict = _deaf = null;
        _phase = _Phase.ready;
      });

  /// The points of the whole game, out of 100.
  int get _score =>
      (_scores.fold(0.0, (sum, s) => sum + s) / _words * 100).round();

  Future<void> _listen() async {
    if (_phase == _Phase.listening) return Hearing.instance.stop();
    await Tts.instance.stop();
    if (!mounted) return;
    HapticFeedback.selectionClick();
    final word = _target!;
    setState(() {
      _phase = _Phase.listening;
      _verdict = _deaf = null;
    });
    final (heard, deaf) = await Hearing.instance.listen();
    if (!mounted || _target != word || _phase != _Phase.listening) return;
    if (deaf != null) {
      return setState(() {
        _deaf = deaf;
        _phase = _Phase.ready;
      });
    }
    final verdict = judge(word.word, heard);
    _scores.last = max(_scores.last, verdict.score);
    if (verdict.score >= _good) {
      HapticFeedback.lightImpact();
      AppScope.read(context).spoken(word.word);
      final size = MediaQuery.sizeOf(context);
      _fieldKey.currentState?.burst(Offset(size.width / 2, size.height * 0.45),
          count: 34,
          colors: const [Night.star, Colors.white, Color(0xFFC9EE8A)],
          speed: 460,
          ring: true);
    } else {
      HapticFeedback.heavyImpact();
    }
    setState(() {
      _verdict = verdict;
      _phase = _Phase.judged;
    });
  }

  void _next() {
    final t = _target!;
    if (_scores.last < _good) _unclear.add((t.word, t.meaning));
    if (_index < _words - 1) {
      _index++;
      return _ask();
    }
    final good = _scores.where((s) => s >= _good).length;
    _xp = _score ~/ 4 + good * 2;
    _isBest =
        AppScope.read(context).finishGame(SpeakGame.id, _score, xpEarned: _xp);
    setState(() => _phase = _Phase.over);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = _target;
    return GameScaffold(
      look: GameLook.speak,
      scenery: Scenery.mountains,
      child: Stack(children: [
        SafeArea(
          child: t == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  GameBar(
                    middle: GameProgress(
                        (_index + (_phase == _Phase.judged ? 1 : 0)) / _words),
                    score: _score,
                  ),
                  Expanded(child: _board(s, t)),
                  if (_phase == _Phase.judged) _judgement(s, t, _verdict!),
                ]),
        ),
        ParticleField(key: _fieldKey),
        if (_phase == _Phase.over)
          GameOverCard(
            title: s.quizDone,
            subtitle:
                s.saidWell(_scores.where((s) => s >= _good).length, _words),
            score: _score,
            total: 100,
            best: AppScope.read(context).bestScore(SpeakGame.id),
            isBest: _isBest,
            xp: _xp,
            review: _unclear,
            onReplay: _start,
            onExit: () => Navigator.pop(context),
          ),
      ]),
    );
  }

  Widget _judgement(S s, GameWord t, Verdict v) {
    final good = v.score >= _good;
    return TeachCard(
      right: good,
      title: s.clearness((v.score * 100).round(), good: good),
      details: [
        if (v.score < 1) s.heardAs(v.heard),
        if (v.slip case final slip? when !good || v.score < 0.9) s.tip(slip),
      ],
      word: SpeakButton(t.word),
      button: _index < _words - 1 ? s.nextWord : s.finish,
      onNext: _next,
      other: good ? null : s.sayAgain,
      onOther: _listen,
    );
  }

  Widget _board(S s, GameWord t) {
    final listening = _phase == _Phase.listening;
    final rate = AppScope.of(context).speechRate;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: max(0, box.maxHeight - 24)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                decoration: glass(edge: GameLook.speak.accent, radius: 32),
                child: Column(children: [
                  FittedBox(
                    child: Text(t.word,
                        style: const TextStyle(
                            fontSize: 44,
                            height: 1.3,
                            fontWeight: FontWeight.w800)),
                  ),
                  Text(t.meaning,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18, color: Night.soft)),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: listening
                        ? null
                        : () => Tts.instance.speak(t.word, rate: rate),
                    icon: Icon(Icons.volume_up_rounded,
                        color: GameLook.speak.accent),
                    label: Text(s.hearIt),
                  ),
                ]),
              ),
              if (_phase != _Phase.judged) ...[
                const SizedBox(height: 8),
                Pressable(
                  onTap: _listen,
                  child: Semantics(
                    button: true,
                    label: listening ? s.stopListening : s.sayIt,
                    child: _Mic(listening: listening),
                  ),
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    listening
                        ? s.listeningNow
                        : switch (_deaf) {
                            null => s.sayIt,
                            Deaf.quiet => s.heardNothing,
                            Deaf.network => s.noSpeechNetwork,
                            Deaf.off => s.noMicrophone,
                          },
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Night.soft),
                  onPressed: listening ? null : _next,
                  child: Text(s.skipWord),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The microphone button. Rings around it grow with the voice.
class _Mic extends StatelessWidget {
  const _Mic({required this.listening});
  final bool listening;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 240,
        height: 168,
        child: ValueListenableBuilder<double>(
          valueListenable: Hearing.instance.level,
          builder: (context, level, child) => TweenAnimationBuilder<double>(
            tween: Tween(end: listening ? 0.25 + 0.75 * level : 0),
            duration: const Duration(milliseconds: 160),
            builder: (context, loud, child) =>
                CustomPaint(painter: _RingsPainter(loud), child: child),
            child: child,
          ),
          child: Center(
            child: Container(
              width: 104,
              height: 104,
              decoration: raised(listening ? Night.coral : Night.star,
                  radius: 52, depth: 7),
              child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 52, color: Night.ink),
            ),
          ),
        ),
      );
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter(this.loud);

  /// 0 at rest, 1 at the top of the voice.
  final double loud;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    drawGlow(canvas, c, 92, Night.star.withValues(alpha: 0.25 + 0.2 * loud));
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
          c,
          54 + i * 10 * loud,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = GameLook.speak.accent.withValues(alpha: loud / i));
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.loud != loud;
}
