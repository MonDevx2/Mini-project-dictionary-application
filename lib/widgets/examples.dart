import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../data/dictionary_db.dart';
import '../data/sentences.dart';
import 'common.dart';

/// Sentences with a word. A tap on any other word in them shows its meaning,
/// since the sentences have no translation.
class ExamplesCard extends StatelessWidget {
  const ExamplesCard(this.sentences, {super.key});
  final List<Sentence> sentences;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
        child: Text(s.examples,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(s.examplesHint,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(children: [
            for (final (i, x) in sentences.indexed) ...[
              if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 6, 10),
                child: Row(children: [
                  Expanded(child: _TapWords(x)),
                  const SizedBox(width: 4),
                  SpeakButton(x.text, tooltip: s.listen),
                ]),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }
}

class _TapWords extends StatefulWidget {
  const _TapWords(this.sentence);
  final Sentence sentence;

  @override
  State<_TapWords> createState() => _TapWordsState();
}

class _TapWordsState extends State<_TapWords> {
  static final _word = RegExp(r"[A-Za-z]+(?:'[a-z]+)?");

  /// What a tap does, for each word where it starts in the sentence.
  final _taps = <int, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _tell(String form) async {
    final word = form.replaceFirst(RegExp(r"'s$"), '');
    final hit = (await DictionaryDb.instance.headwordsOf([word]))[word];
    if (!mounted) return;
    final s = S.of(context);
    if (hit == null) return showToast(context, '${s.notFound}: $word');
    showToast(context, '${hit.word}  ${hit.preview}',
        actionLabel: s.open, onAction: () => openWord(context, hit.word));
  }

  List<InlineSpan> _spans(String text, int from) {
    final out = <InlineSpan>[];
    var at = 0;
    for (final m in _word.allMatches(text)) {
      final w = m[0]!;
      if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start)));
      out.add(TextSpan(
          text: w,
          recognizer: w.length < 2
              ? null
              : _taps.putIfAbsent(from + m.start,
                  () => TapGestureRecognizer()..onTap = () => _tell(w))));
      at = m.end;
    }
    return out..add(TextSpan(text: text.substring(at)));
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.sentence;
    return Text.rich(
      TextSpan(children: [
        ..._spans(x.before, 0),
        TextSpan(
            text: x.word, style: const TextStyle(fontWeight: FontWeight.w800)),
        ..._spans(x.after, x.before.length + x.word.length),
      ]),
      style: const TextStyle(fontSize: 17, height: 1.5),
    );
  }
}
