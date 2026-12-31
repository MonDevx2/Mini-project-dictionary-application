import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/word_lists.dart';
import '../games/game_art.dart';
import '../games/game_fx.dart';
import '../games/game_over_sheet.dart';
import '../games/game_sky.dart';
import '../games/game_ui.dart';
import '../games/word_pool.dart';
import '../widgets/common.dart';

class _Question {
  _Question(this.word, this.options, this.answer);
  final GameWord word;
  final List<String> options;
  final int answer;
  int? picked;
  final shaker = GlobalKey<ShakerState>();
  final rightTile = GlobalKey();
}

/// Multiple-choice vocabulary practice.
class QuizPage extends StatefulWidget {
  const QuizPage({super.key});
  static const id = 'quiz';

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  static const _length = 10;
  List<_Question>? _questions;
  int _current = 0;
  bool _loading = false;
  bool _newBest = false;
  final _fieldKey = GlobalKey<ParticleFieldState>();

  int get _score => _questions?.where((q) => q.picked == q.answer).length ?? 0;

  Future<void> _start({required bool fromSaved}) async {
    setState(() => _loading = true);
    final pool = await WordPool.load(AppScope.read(context),
        minLen: 2, maxLen: 14, maxMeaning: 32, onlyMine: fromSaved);
    final questions = <_Question>[];
    for (var i = 0; i < _length; i++) {
      final word = pool.next();
      final options = [
        word.meaning,
        for (final w in await pool.wrongAnswers(word, 3)) w.meaning,
      ]..shuffle();
      questions.add(_Question(word, options, options.indexOf(word.meaning)));
    }
    if (!mounted) return;
    setState(() {
      _questions = questions;
      _current = 0;
      _loading = false;
      _newBest = false;
    });
  }

  void _pick(int i, Offset at) {
    final q = _questions![_current];
    if (q.picked != null) return;
    final app = AppScope.read(context);
    i == q.answer ? app.practised(q.word.word) : app.missed(q.word.word);
    if (i == q.answer) {
      _fieldKey.currentState?.burst(at,
          count: 30,
          colors: const [Night.star, Colors.white, Color(0xFFFFC093)],
          ring: true);
    } else {
      q.shaker.currentState?.shake();
    }
    setState(() => q.picked = i);
    // On a short screen the right answer may be out of sight.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tile = q.rightTile.currentContext;
      if (tile == null) return;
      Scrollable.ensureVisible(tile,
          alignment: 0.5, duration: const Duration(milliseconds: 300));
    });
  }

  void _next() {
    setState(() {
      _current++;
      if (_current >= _questions!.length) {
        _newBest = AppScope.read(context)
            .finishGame(QuizPage.id, _score, xpEarned: _score * 5);
      }
    });
  }

  void _toIntro() => setState(() => _questions = null);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final q = _questions;
    final over = q != null && _current >= q.length;
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (q == null) {
      body = _intro(context, s);
    } else {
      // The last question stays behind the result.
      body = _question(s, q, over ? q.length - 1 : _current);
    }
    final shown = over ? _current - 1 : _current;
    return GameScaffold(
      look: GameLook.quiz,
      scenery: Scenery.horizon,
      child: Stack(children: [
        SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(
                key: ValueKey('${q == null}-$shown-$_loading'), child: body),
          ),
        ),
        ParticleField(key: _fieldKey),
        if (over)
          GameOverCard(
            title: s.quizDone,
            subtitle: s.quizScore(_score, q.length),
            score: _score,
            total: q.length,
            best: AppScope.of(context).bestScore(QuizPage.id),
            isBest: _newBest,
            xp: _score * 5,
            review: [
              for (final m in q)
                if (m.picked != m.answer) (m.word.word, m.word.meaning)
            ],
            onReplay: _toIntro,
            onExit: () => Navigator.pop(context),
          ),
      ]),
    );
  }

  Widget _intro(BuildContext context, S s) {
    final app = AppScope.of(context);
    final savedEnglish = app.favorites.where((w) => !isThaiText(w)).length;
    return Column(children: [
      const GameBar(),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 36),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _Emblem(),
                  const SizedBox(height: 18),
                  Text(s.quizTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 32,
                          height: 1.35,
                          fontWeight: FontWeight.w800)),
                  Text(s.quizIntro,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, color: Night.soft)),
                  const SizedBox(height: 16),
                  GlassPill(
                    icon: Icons.emoji_events_rounded,
                    color: Night.star,
                    height: 40,
                    child: Text(
                        '${s.bestScore} '
                        '${app.bestScore(QuizPage.id)} / $_length',
                        style: const TextStyle(fontSize: 15)),
                  ),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    style: gameButton(),
                    onPressed: savedEnglish >= 4
                        ? () => _start(fromSaved: true)
                        : null,
                    icon: const Icon(Icons.star_rounded),
                    label: Text(s.quizFromSaved),
                  ),
                  if (savedEnglish < 4)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(s.quizNeedSaved,
                          textAlign: TextAlign.center,
                          style:
                              const TextStyle(fontSize: 13, color: Night.soft)),
                    ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: gameButton(color: GameLook.quiz.accent),
                    onPressed: () => _start(fromSaved: false),
                    icon: const Icon(Icons.shuffle_rounded),
                    label: Text(s.quizRandom),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _question(S s, List<_Question> qs, int index) {
    final q = qs[index];
    final answered = q.picked != null;
    final right = q.picked == q.answer;
    final tall = MediaQuery.sizeOf(context).height >= 700;
    return Column(children: [
      GameBar(
        onClose: _toIntro,
        middle: GameProgress((index + (answered ? 1 : 0)) / qs.length),
        score: _score,
      ),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _wordCard(s, q, index, qs.length),
                  const SizedBox(height: 22),
                  Shaker(
                    key: q.shaker,
                    child: Column(children: [
                      for (final (i, opt) in q.options.indexed)
                        Padding(
                          key: i == q.answer ? q.rightTile : null,
                          padding: const EdgeInsets.only(bottom: 14),
                          child: FadeSlideIn(
                            delay: Duration(milliseconds: 50 * i),
                            child: _OptionTile(
                              letter: 'ABCD'[i],
                              label: opt,
                              state: !answered
                                  ? _OptState.idle
                                  : i == q.answer
                                      ? _OptState.correct
                                      : i == q.picked
                                          ? _OptState.wrong
                                          : _OptState.dimmed,
                              onTap: (at) => _pick(i, at),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      // Room for the answer, so that the options stay put when it comes. A
      // short screen has none to spare.
      ConstrainedBox(
        constraints: BoxConstraints(minHeight: tall ? 124 : 0),
        child: !answered
            ? null
            : FadeSlideIn(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    GlassPill(
                      icon: right
                          ? Icons.check_circle_rounded
                          : Icons.lightbulb_rounded,
                      color: right ? Night.star : Night.coral,
                      child: Text(right ? s.correct : s.wrong,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      style: gameButton(),
                      onPressed: _next,
                      child: Text(index == qs.length - 1 ? s.finish : s.next),
                    ),
                  ]),
                ),
              ),
      ),
    ]);
  }

  Widget _wordCard(S s, _Question q, int index, int count) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
        decoration: glass(edge: GameLook.quiz.accent, radius: 32),
        child: Column(children: [
          GlassPill(
            color: GameLook.quiz.accent,
            height: 30,
            child: Text(s.quizProgress(index + 1, count),
                style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(height: 14),
          Text(s.quizQuestion,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Night.soft)),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            // As wide as the button, so that the word is in the middle.
            const SizedBox(width: 44),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(q.word.word,
                    style: const TextStyle(
                        fontSize: 36,
                        height: 1.35,
                        fontWeight: FontWeight.w800)),
              ),
            ),
            SizedBox(width: 44, child: SpeakButton(q.word.word)),
          ]),
        ]),
      );
}

/// The picture of the quiz on its first screen, floating in a soft light.
class _Emblem extends StatelessWidget {
  const _Emblem();

  @override
  Widget build(BuildContext context) => Loop(
        period: const Duration(seconds: 5),
        builder: (context, clock) => AnimatedBuilder(
          animation: clock,
          builder: (context, child) => Transform.translate(
              offset: Offset(0, 5 * sin(clock.value * 2 * pi)), child: child),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(36),
              boxShadow: [
                BoxShadow(
                    color: GameLook.quiz.accent.withValues(alpha: 0.45),
                    blurRadius: 44),
              ],
            ),
            child: const GamePicture(GameArt.choices, GameLook.quiz, size: 144),
          ),
        ),
      );
}

enum _OptState { idle, correct, wrong, dimmed }

class _OptionTile extends StatelessWidget {
  const _OptionTile(
      {required this.letter,
      required this.label,
      required this.state,
      required this.onTap});
  final String letter;
  final String label;
  final _OptState state;

  /// Called with the middle of the tile on the screen.
  final ValueChanged<Offset> onTap;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData? icon) = switch (state) {
      _OptState.idle || _OptState.dimmed => (const Color(0xFFE9E1FA), null),
      _OptState.correct => (Night.star, Icons.check_rounded),
      _OptState.wrong => (const Color(0xFFFF9C89), Icons.close_rounded),
    };
    final idle = state == _OptState.idle;
    return Semantics(
      button: true,
      child: Pressable(
        onTap: !idle
            ? null
            : () {
                final box = context.findRenderObject()! as RenderBox;
                onTap(box.localToGlobal(box.size.center(Offset.zero)));
              },
        child: AnimatedOpacity(
          opacity: state == _OptState.dimmed ? 0.4 : 1,
          duration: const Duration(milliseconds: 250),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
            decoration: raised(color, radius: 20),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Color(0xFF353B9E)),
                child: icon != null
                    ? Icon(icon, size: 24, color: Colors.white)
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(letter,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 18,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: Night.ink)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
