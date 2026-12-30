import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../widgets/common.dart';

class _Question {
  _Question(this.word, this.options, this.answer);
  final String word;
  final List<String> options;
  final int answer;
  int? picked;
}

/// Multiple-choice vocabulary practice.
class QuizPage extends StatefulWidget {
  const QuizPage({super.key});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  static const _length = 10;
  List<_Question>? _questions;
  int _current = 0;
  bool _loading = false;
  bool _newBest = false;

  int get _score => _questions?.where((q) => q.picked == q.answer).length ?? 0;

  Future<void> _start({required bool fromSaved}) async {
    setState(() => _loading = true);
    final db = DictionaryDb.instance;
    final rnd = Random();
    final targets = <WordHit>[];

    if (fromSaved) {
      final saved = AppScope.read(context)
          .favorites
          .where((w) => !isThaiText(w))
          .toList()
        ..shuffle(rnd);
      for (final w in saved.take(_length)) {
        final e = await db.lookup(w);
        if (e != null && e.senses.isNotEmpty) {
          targets.add(WordHit(e.word, e.senses.first.translation, true));
        }
      }
    }
    if (targets.length < _length) {
      targets.addAll(await db.randomHits(_length - targets.length));
    }
    final distractors = await db.randomHits(_length * 4);

    final questions = <_Question>[];
    var d = 0;
    for (final t in targets) {
      final opts = <String>{t.preview};
      while (opts.length < 4 && d < distractors.length) {
        opts.add(distractors[d++].preview);
      }
      final list = opts.toList()..shuffle(rnd);
      questions.add(_Question(t.word, list, list.indexOf(t.preview)));
    }
    if (!mounted) return;
    setState(() {
      _questions = questions..shuffle(rnd);
      _current = 0;
      _loading = false;
      _newBest = false;
    });
  }

  void _pick(int i) {
    final q = _questions![_current];
    if (q.picked != null) return;
    setState(() => q.picked = i);
  }

  void _next() {
    setState(() {
      _current++;
      if (_current >= _questions!.length) {
        _newBest = AppScope.read(context)
            .finishGame('quiz', _score, xpEarned: _score * 5);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final q = _questions;
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (q == null) {
      body = _intro(context, s);
    } else if (_current >= q.length) {
      body = _result(context, s, q);
    } else {
      body = _question(context, s, q);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(s.quizTitle),
        actions: [
          if (q != null && !_loading)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _questions = null),
            ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
            key: ValueKey('${q == null}-$_current-$_loading'), child: body),
      ),
    );
  }

  Widget _intro(BuildContext context, S s) {
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final savedEnglish = app.favorites.where((w) => !isThaiText(w)).length;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.school_rounded, size: 72, color: scheme.primary),
        const SizedBox(height: 16),
        Text(s.quizTitle,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(s.quizIntro,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 24),
        Card(
          child: ListTile(
            leading: const Icon(Icons.emoji_events_outlined),
            title: Text(s.bestScore),
            trailing: Text('${app.bestScore("quiz")} / $_length',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: savedEnglish >= 4 ? () => _start(fromSaved: true) : null,
          icon: const Icon(Icons.star_rounded),
          label: Text(s.quizFromSaved),
        ),
        if (savedEnglish < 4)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(s.quizNeedSaved,
                textAlign: TextAlign.center,
                style:
                    text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => _start(fromSaved: false),
          icon: const Icon(Icons.shuffle_rounded),
          label: Text(s.quizRandom),
        ),
      ],
    );
  }

  Widget _question(BuildContext context, S s, List<_Question> qs) {
    final q = qs[_current];
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final answered = q.picked != null;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(s.quizProgress(_current + 1, qs.length),
            style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
              value: (_current + (answered ? 1 : 0)) / qs.length, minHeight: 8),
        ),
        const SizedBox(height: 24),
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
            child: Column(children: [
              Text(s.quizQuestion,
                  style: TextStyle(color: scheme.onPrimaryContainer)),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(
                  child: Text(q.word,
                      textAlign: TextAlign.center,
                      style: text.headlineMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700)),
                ),
                SpeakButton(q.word),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        for (final (i, opt) in q.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OptionTile(
              label: opt,
              state: !answered
                  ? _OptState.idle
                  : i == q.answer
                      ? _OptState.correct
                      : i == q.picked
                          ? _OptState.wrong
                          : _OptState.dimmed,
              onTap: () => _pick(i),
            ),
          ),
        if (answered) ...[
          const SizedBox(height: 8),
          Text(
            q.picked == q.answer ? s.correct : s.wrong,
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: q.picked == q.answer ? Colors.green : scheme.error),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _next,
            child: Text(_current == qs.length - 1 ? s.finish : s.next),
          ),
        ],
      ],
    );
  }

  Widget _result(BuildContext context, S s, List<_Question> qs) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final missed = qs.where((q) => q.picked != q.answer).toList();
    final ratio = _score / qs.length;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: SizedBox(
            width: 140,
            height: 140,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(
                value: ratio,
                strokeWidth: 12,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
              Center(
                child: Text('$_score/${qs.length}',
                    style: text.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        Text(s.quizDone,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        Text(s.quizScore(_score, qs.length), textAlign: TextAlign.center),
        if (_newBest)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(
                child: Chip(
                    avatar: const Icon(Icons.emoji_events, size: 18),
                    label: Text('${s.bestScore}!'))),
          ),
        if (missed.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(s.review,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Card(
            child: Column(children: [
              for (final m in missed)
                ListTile(
                  title: Text(m.word),
                  subtitle: Text(m.options[m.answer]),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openWord(context, m.word),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => setState(() => _questions = null),
          icon: const Icon(Icons.replay_rounded),
          label: Text(s.playAgain),
        ),
      ],
    );
  }
}

enum _OptState { idle, correct, wrong, dimmed }

class _OptionTile extends StatelessWidget {
  const _OptionTile(
      {required this.label, required this.state, required this.onTap});
  final String label;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color bg, Color border, IconData? icon) = switch (state) {
      _OptState.idle => (
          scheme.surfaceContainerLow,
          scheme.outlineVariant,
          null
        ),
      _OptState.correct => (
          Colors.green.withValues(alpha: 0.15),
          Colors.green,
          Icons.check_circle
        ),
      _OptState.wrong => (scheme.errorContainer, scheme.error, Icons.cancel),
      _OptState.dimmed => (
          scheme.surfaceContainerLow,
          scheme.outlineVariant.withValues(alpha: 0.4),
          null
        ),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: state == _OptState.idle ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 16,
                      color: state == _OptState.dimmed
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface)),
            ),
            if (icon != null) Icon(icon, color: border),
          ]),
        ),
      ),
    );
  }
}
