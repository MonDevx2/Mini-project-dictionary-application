import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../data/sentences.dart';
import '../data/word_lists.dart';
import '../widgets/common.dart';
import 'game_art.dart';
import 'game_fx.dart';
import 'game_over_sheet.dart';
import 'game_sky.dart';
import 'game_ui.dart';
import 'word_pool.dart';

/// The sentences with [word] that can be asked about: long enough to tell
/// something, short enough for a phone, and with the word once, just as it is
/// in the dictionary. "Sue" for the verb sue is someone's name.
List<Sentence> gapsFor(String word, List<Sentence> all) {
  final again = RegExp('\\b${RegExp.escape(word)}', caseSensitive: false);
  return [
    for (final x in all)
      if ((x.word == word ||
              x.before.isEmpty && x.word.toLowerCase() == word) &&
          x.text.length <= 90 &&
          '${x.before} ${x.after}'.trim().split(RegExp(r'\s+')).length >= 3 &&
          !again.hasMatch(x.before) &&
          !again.hasMatch(x.after))
        x
  ];
}

class _Gap {
  _Gap(this.word, this.sentence, this.options, this.meaning);
  final GameWord word;
  final Sentence sentence;
  final List<String> options;

  /// Everything the word can mean, most typical first.
  final String meaning;

  final wrong = <int>{};
  bool hinted = false;
  bool solved = false;

  int get answer => options.indexOf(word.word);

  /// The second mistake ends it.
  bool get done => solved || wrong.length > 1;
  int get points => !solved
      ? 0
      : hinted
          ? 5
          : 10;
  final shaker = GlobalKey<ShakerState>();
}

/// Pick the word that is missing from a sentence. More than one may seem to
/// fit, so the first mistake only shows what the missing word means.
class FillGame extends StatefulWidget {
  const FillGame({super.key});
  static const id = 'fill';

  @override
  State<FillGame> createState() => _FillGameState();
}

class _FillGameState extends State<FillGame> {
  static const _length = 10;

  final _fieldKey = GlobalKey<ParticleFieldState>();
  List<_Gap>? _gaps;
  int _index = 0;
  bool _over = false;
  bool _isBest = false;
  int _xp = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    Tts.instance.stop();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _gaps = null;
      _index = 0;
      _over = false;
    });
    final pool =
        await WordPool.load(AppScope.read(context), maxLen: 12, maxMeaning: 30);
    final sentences = await Sentences.load();
    final gaps = <_Gap>[];
    while (gaps.length < _length) {
      final word = pool.next();
      final fitting =
          gapsFor(word.word, sentences.of(word.word)).take(2).toList();
      if (fitting.isEmpty) continue;
      final options = [
        word.word,
        for (final w in await pool.wrongAnswers(word, 3)) w.word,
      ]..shuffle();
      final entry = await DictionaryDb.instance.lookup(word.word);
      gaps.add(_Gap(
        word,
        (fitting..shuffle()).first,
        options,
        {
          word.meaning,
          for (final x in entry?.senses ?? const <Sense>[]) x.translation,
        }.take(3).join(', '),
      ));
    }
    if (!mounted) return;
    setState(() => _gaps = gaps);
  }

  int get _score => _gaps?.fold(0, (sum, g) => sum! + g.points) ?? 0;

  void _pick(_Gap g, int i, Offset at) {
    if (g.done || g.wrong.contains(i)) return;
    final app = AppScope.read(context);
    setState(() {
      if (i == g.answer) {
        g.solved = true;
        app.practised(g.word.word);
        HapticFeedback.lightImpact();
        _fieldKey.currentState?.burst(at,
            count: 30,
            colors: const [Night.star, Colors.white, Color(0xFFF3DFBE)],
            ring: true);
      } else {
        g.wrong.add(i);
        g.hinted = true;
        HapticFeedback.heavyImpact();
        g.shaker.currentState?.shake();
        if (g.done) app.missed(g.word.word);
      }
    });
  }

  void _next() => setState(() {
        if (_index < _length - 1) {
          _index++;
          return;
        }
        _xp = _score ~/ 2;
        _isBest = AppScope.read(context)
            .finishGame(FillGame.id, _score, xpEarned: _xp);
        _over = true;
      });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final gaps = _gaps;
    return GameScaffold(
      look: GameLook.fill,
      scenery: Scenery.village,
      child: Stack(children: [
        SafeArea(
          child: gaps == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  GameBar(
                    middle: GameProgress(
                        (_index + (gaps[_index].done ? 1 : 0)) / _length),
                    score: _score,
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: KeyedSubtree(
                          key: ObjectKey(gaps[_index]),
                          child: _board(s, gaps[_index])),
                    ),
                  ),
                ]),
        ),
        ParticleField(key: _fieldKey),
        if (_over)
          GameOverCard(
            title: s.quizDone,
            subtitle: s.quizScore(gaps!.where((g) => g.solved).length, _length),
            score: _score,
            total: _length * 10,
            best: AppScope.read(context).bestScore(FillGame.id),
            isBest: _isBest,
            xp: _xp,
            review: [
              for (final g in gaps)
                if (!g.solved) (g.word.word, g.word.meaning)
            ],
            onReplay: _start,
            onExit: () => Navigator.pop(context),
          ),
      ]),
    );
  }

  Widget _explain(S s, _Gap g) => TeachCard(
        right: g.solved,
        title: g.solved ? s.fillPoints(g.points) : s.fillAnswer(g.word.word),
        details: [s.means(g.word.word, g.meaning)],
        word: SpeakButton(g.sentence.text, tooltip: s.listen),
        button: _index < _length - 1 ? s.nextSentence : s.finish,
        onNext: _next,
      );

  /// The explanation takes the place of the answers, at the bottom.
  Widget _board(S s, _Gap g) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: g.done
                  ? MainAxisAlignment.spaceBetween
                  : MainAxisAlignment.center,
              children: [
                if (g.done) const SizedBox(),
                Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: _sentence(s, g)),
                if (g.done)
                  _explain(s, g)
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Shaker(key: g.shaker, child: _answers(g)),
                  ),
              ],
            ),
          ),
        ),
      );

  Widget _answers(_Gap g) => Column(children: [
        for (final (i, option) in g.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: FadeSlideIn(
              delay: Duration(milliseconds: 50 * i),
              child: OptionTile(
                letter: 'ABCD'[i],
                label: option,
                state:
                    g.wrong.contains(i) ? OptionState.wrong : OptionState.idle,
                onTap: (at) => _pick(g, i, at),
              ),
            ),
          ),
      ]);

  Widget _sentence(S s, _Gap g) {
    const style = TextStyle(fontSize: 23, height: 1.6);
    final x = g.sentence;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: glass(edge: GameLook.fill.accent, radius: 32),
      child: Column(children: [
        Text(s.fillPrompt,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Night.soft)),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: x.before),
            g.done
                ? TextSpan(
                    text: x.word,
                    style: TextStyle(
                        color: g.solved ? Night.star : Night.coral,
                        fontWeight: FontWeight.w800))
                : const WidgetSpan(
                    alignment: PlaceholderAlignment.middle, child: _Blank()),
            TextSpan(text: x.after),
          ]),
          textAlign: TextAlign.center,
          style: style,
        ),
        const SizedBox(height: 6),
        if (g.done)
          const SizedBox(height: 6)
        else if (g.hinted)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Semantics(
              liveRegion: true,
              child: Text(
                [if (g.wrong.isNotEmpty) s.fillAgain, s.fillHint(g.meaning)]
                    .join('\n'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: GameLook.fill.accent),
              ),
            ),
          )
        else
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => setState(() => g.hinted = true),
            icon: Icon(Icons.lightbulb_rounded, color: GameLook.fill.accent),
            label: Text(s.fillAskHint),
          ),
      ]),
    );
  }
}

/// Where the missing word goes.
class _Blank extends StatelessWidget {
  const _Blank();

  @override
  Widget build(BuildContext context) => Semantics(
        label: S.of(context).fillBlank,
        child: Container(
          width: 92,
          height: 34,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: GameLook.fill.accent, width: 2),
          ),
        ),
      );
}
