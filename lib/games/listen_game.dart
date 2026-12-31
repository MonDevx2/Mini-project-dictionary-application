import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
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

enum _Phase { loading, playing, right, teach, over }

/// Dictation: hear a word and type it. The Thai meaning is on screen, which
/// also tells words that sound the same apart (right, write).
class ListenGame extends StatefulWidget {
  const ListenGame({super.key});
  static const id = 'listen';

  @override
  State<ListenGame> createState() => _ListenGameState();
}

class _ListenGameState extends State<ListenGame> {
  static const _words = 10;

  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _fieldKey = GlobalKey<ParticleFieldState>();
  final _shakeKey = GlobalKey<ShakerState>();

  late WordPool _pool;
  _Phase _phase = _Phase.loading;
  GameWord? _target;
  int _index = 0;
  int _score = 0;
  int _right = 0;
  int _combo = 0;
  bool _noVoice = false;
  final _missed = <(String, String)>[];
  bool _isBest = false;
  int _xp = 0;

  @override
  void initState() {
    super.initState();
    Tts.instance.speaksEnglish().then((ok) {
      if (mounted && !ok) setState(() => _noVoice = true);
    });
    _start();
  }

  @override
  void dispose() {
    Tts.instance.stop();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _phase = _Phase.loading);
    _pool = await WordPool.load(AppScope.read(context), maxMeaning: 30);
    if (!mounted) return;
    _index = 0;
    _score = 0;
    _right = 0;
    _combo = 0;
    _missed.clear();
    _ask();
  }

  void _ask() {
    _controller.clear();
    setState(() {
      _target = _pool.next();
      _phase = _Phase.playing;
    });
    _focus.requestFocus();
    _say();
  }

  void _say({bool slow = false}) {
    final rate = AppScope.read(context).speechRate;
    Tts.instance.speak(_target!.word, rate: slow ? rate * 0.5 : rate);
  }

  void _check() {
    final typed = _controller.text.trim().toLowerCase();
    if (_phase != _Phase.playing || typed.isEmpty) return;
    final app = AppScope.read(context);
    final t = _target!;
    if (typed == t.word.toLowerCase()) {
      HapticFeedback.lightImpact();
      app.practised(t.word, produced: true);
      _right++;
      _combo++;
      _score += 10 + (_combo - 1) * 2;
      final size = MediaQuery.sizeOf(context);
      _fieldKey.currentState?.burst(Offset(size.width / 2, size.height * 0.3),
          count: 34,
          colors: const [Night.star, Colors.white, Color(0xFF8CEBD2)],
          speed: 460,
          ring: true);
      setState(() => _phase = _Phase.right);
      Future.delayed(const Duration(milliseconds: 1100), () {
        if (mounted && _phase == _Phase.right) _next();
      });
      return;
    }
    HapticFeedback.heavyImpact();
    _shakeKey.currentState?.shake();
    _focus.unfocus();
    app.missed(t.word);
    if (!_missed.any((m) => m.$1 == t.word)) _missed.add((t.word, t.meaning));
    if (_index < _words - 4) _pool.askAgain(t);
    _combo = 0;
    setState(() => _phase = _Phase.teach);
  }

  void _next() {
    if (_index < _words - 1) {
      _index++;
      return _ask();
    }
    _focus.unfocus();
    _xp = _score ~/ 2 + _right * 2;
    _isBest =
        AppScope.read(context).finishGame(ListenGame.id, _score, xpEarned: _xp);
    setState(() => _phase = _Phase.over);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = _target;
    return GameScaffold(
      look: GameLook.listen,
      scenery: Scenery.forest,
      child: Stack(children: [
        SafeArea(
          child: t == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  GameBar(
                    middle: GameProgress(
                        (_index + (_phase == _Phase.playing ? 0 : 1)) / _words),
                    score: _score,
                  ),
                  Expanded(child: _board(s, t)),
                  if (_phase == _Phase.teach)
                    TeachCard(
                      title: s.means(t.word, t.meaning),
                      details: [s.youTyped(_controller.text.trim())],
                      note: _index < _words - 4 ? s.comesBack : null,
                      word: SpeakButton(t.word),
                      button: _index < _words - 1 ? s.nextWord : s.finish,
                      onNext: _next,
                    ),
                ]),
        ),
        ParticleField(key: _fieldKey),
        if (_phase == _Phase.over)
          GameOverCard(
            title: s.quizDone,
            subtitle: s.quizScore(_right, _words),
            score: _score,
            best: AppScope.read(context).bestScore(ListenGame.id),
            isBest: _isBest,
            xp: _xp,
            review: _missed,
            onReplay: _start,
            onExit: () => Navigator.pop(context),
          ),
      ]),
    );
  }

  Widget _board(S s, GameWord t) {
    final right = _phase == _Phase.right;
    final teach = _phase == _Phase.teach;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: max(0, box.maxHeight - 24)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Pressable(
                onTap: _say,
                child: Semantics(
                  button: true,
                  label: s.listen,
                  child: ValueListenableBuilder<String?>(
                    valueListenable: Tts.instance.speaking,
                    builder: (context, speaking, _) =>
                        _Speaker(playing: speaking != null, happy: right),
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: const Color(0x8C0B0D2C),
                  side: BorderSide(
                      color: GameLook.listen.accent.withValues(alpha: 0.35)),
                  padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
                ),
                onPressed: () => _say(slow: true),
                icon: Icon(Icons.slow_motion_video_rounded,
                    color: GameLook.listen.accent),
                label: Text(s.listenSlow),
              ),
              const SizedBox(height: 14),
              Shaker(
                key: _shakeKey,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                  decoration: glass(edge: GameLook.listen.accent, radius: 32),
                  child: Column(children: [
                    Text(t.meaning,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 22,
                            height: 1.35,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _controller,
                      focusNode: _focus,
                      readOnly: right || teach,
                      autocorrect: false,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.none,
                      textAlign: TextAlign.center,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
                        LengthLimitingTextInputFormatter(20),
                      ],
                      onChanged: (_) => setState(() {}),
                      onEditingComplete: _check,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: right || teach ? Night.ink : Colors.white,
                      ),
                      decoration: InputDecoration(
                        hintText: s.listenHint,
                        hintStyle: const TextStyle(
                            fontSize: 18,
                            letterSpacing: 0,
                            fontWeight: FontWeight.w400,
                            color: Night.soft),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        enabledBorder: _border(right || teach
                            ? Colors.transparent
                            : Colors.white.withValues(alpha: 0.18)),
                        focusedBorder: _border(right || teach
                            ? Colors.transparent
                            : GameLook.listen.accent),
                        fillColor: right
                            ? Night.star
                            : teach
                                ? Night.coralPaper
                                : const Color(0xFF0F1238),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              if (_phase == _Phase.playing)
                FilledButton(
                  style: gameButton(),
                  onPressed: _controller.text.trim().isEmpty ? null : _check,
                  child: Text(s.check),
                ),
              if (_noVoice && !teach)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(s.noVoice,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, color: Night.soft)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: color, width: 2));
}

/// The large listen button. Waves run out from it while a word is spoken.
class _Speaker extends StatelessWidget {
  const _Speaker({required this.playing, required this.happy});
  final bool playing;
  final bool happy;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: playing ? 1 : 0),
        duration: const Duration(milliseconds: 300),
        builder: (context, loud, child) => Loop(
          period: const Duration(milliseconds: 2400),
          builder: (context, clock) =>
              CustomPaint(painter: _WavesPainter(clock, loud), child: child),
        ),
        child: SizedBox(
          width: 280,
          height: 176,
          child: Center(
            child: Container(
              width: 112,
              height: 112,
              decoration: raised(Night.star, radius: 56, depth: 7),
              child: Icon(happy ? Icons.check_rounded : Icons.volume_up_rounded,
                  size: 56, color: Night.ink),
            ),
          ),
        ),
      );
}

class _WavesPainter extends CustomPainter {
  _WavesPainter(this.clock, this.loud) : super(repaint: clock);
  final Animation<double> clock;

  /// 0 at rest, 1 while a word is spoken.
  final double loud;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final accent = GameLook.listen.accent;
    drawGlow(canvas, c, 104, Night.star.withValues(alpha: 0.3 + 0.12 * loud));
    final ring = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 3; i++) {
      final v = (clock.value + i / 3) % 1;
      canvas.drawCircle(
          c,
          60 + v * (18 + 20 * loud),
          ring
            ..strokeWidth = 1 + 2 * (1 - v)
            ..color =
                Night.star.withValues(alpha: (1 - v) * (0.3 + 0.4 * loud)));
    }
    final bar = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final beat =
          0.5 + 0.5 * sin((clock.value * (3 + i % 2) + i * 0.29) * pi * 2);
      final h = 3 + (20 - i * 3) * (0.12 + 0.88 * loud * beat);
      bar.color = accent.withValues(alpha: 0.85 - i * 0.17);
      for (final side in const [-1, 1]) {
        final x = c.dx + side * (90 + i * 13);
        canvas.drawLine(Offset(x, c.dy - h), Offset(x, c.dy + h), bar);
      }
    }
  }

  @override
  bool shouldRepaint(_WavesPainter old) => old.loud != loud;
}
