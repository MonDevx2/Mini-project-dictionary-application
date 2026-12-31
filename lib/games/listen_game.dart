import 'package:flutter/material.dart';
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
          count: 30, colors: const [Night.star, Colors.white]);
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
    return NightScaffold(
      child: Stack(children: [
        SafeArea(
          child: t == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  GameBar(
                    middle: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: (_index + (_phase == _Phase.playing ? 0 : 1)) /
                            _words,
                        minHeight: 8,
                        backgroundColor: Night.raised,
                      ),
                    ),
                    score: AnimatedCount(_score,
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w800)),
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
          constraints: BoxConstraints(minHeight: box.maxHeight - 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Pressable(
                onTap: _say,
                child: Semantics(
                  button: true,
                  label: s.listen,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Night.star,
                      boxShadow: [
                        BoxShadow(
                            color: Night.star.withValues(alpha: 0.18),
                            spreadRadius: 16),
                      ],
                    ),
                    child: const Icon(Icons.volume_up_rounded,
                        size: 56, color: Night.ink),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => _say(slow: true),
                icon: const Icon(Icons.slow_motion_video_rounded),
                label: Text(s.listenSlow),
              ),
              Text(t.meaning,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, color: Night.soft)),
              const SizedBox(height: 20),
              Shaker(
                key: _shakeKey,
                child: TextField(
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
                    fillColor: right
                        ? Night.star
                        : teach
                            ? Night.coralPaper
                            : Night.panel,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_phase == _Phase.playing)
                FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54)),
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
}
