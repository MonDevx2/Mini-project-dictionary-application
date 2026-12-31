import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/reminders.dart';
import '../core/review.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../data/sentences.dart';
import '../data/word_lists.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';

/// Opens a review session. Completes with true if the user wants to go on to
/// the games.
Future<bool> openReview(BuildContext context) async =>
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const ReviewPage())) ??
    false;

class _Card {
  _Card(this.word, this.meaning, this.pos, this.example);
  final String word;
  final String meaning;
  final String? pos;
  final Sentence? example;
  Recall? recall;
}

/// Goes through the words that are due: recall the word, check, and say how
/// well it came back. The answer decides when the word is asked again.
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  static const xpPerCard = 3;

  /// Whether a review is open.
  static bool get isOpen => _ReviewPageState._pages > 0;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  static int _pages = 0;

  List<_Card>? _cards;

  /// Cards still to show: all of them, then the forgotten ones once more.
  final _queue = <_Card>[];
  int _shown = 0;
  bool _open = false;

  bool get _again => _shown >= _cards!.length;
  bool get _done => _shown >= _queue.length;

  @override
  void initState() {
    super.initState();
    _pages++;
    _load();
  }

  @override
  void dispose() {
    _pages--;
    Reminders.instance.plan(); // today's may not be needed any more
    Tts.instance.stop();
    super.dispose();
  }

  Future<void> _load() async {
    final app = AppScope.read(context);
    final lists = await WordLists.load();
    final sentences = await Sentences.load();
    final cards = <_Card>[];
    for (final w in app.dueWords.take(AppState.reviewSize)) {
      final known = lists[w];
      final example = sentences.of(w).firstOrNull;
      if (known != null) {
        cards.add(_Card(w, known.meaning, known.pos, example));
        continue;
      }
      final sense = (await DictionaryDb.instance.lookup(w))?.senses.firstOrNull;
      cards.add(
          _Card(w, sense?.translation ?? '', sense?.partOfSpeech, example));
    }
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _queue
        ..clear()
        ..addAll(cards);
      _shown = 0;
      _open = false;
    });
  }

  void _reveal() {
    HapticFeedback.selectionClick();
    setState(() => _open = true);
    Tts.instance
        .speak(_queue[_shown].word, rate: AppScope.read(context).speechRate);
  }

  void _rate(Recall r) {
    final card = _queue[_shown];
    HapticFeedback.selectionClick();
    AppScope.read(context).rateReview(card.word, r);
    card.recall = r;
    if (r == Recall.forgot) _queue.add(card);
    _next();
  }

  void _next() {
    setState(() {
      _shown++;
      _open = false;
    });
    if (_shown != _queue.length || _cards!.isEmpty) return;
    final right = _cards!.where((c) => c.recall == Recall.remembered).length;
    AppScope.read(context).finishGame('review', right,
        xpEarned: _cards!.length * ReviewPage.xpPerCard);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _cards == null
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: _done ? _result() : _question(),
              ),
      ),
    );
  }

  Widget _question() {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final card = _queue[_shown];
    final english = !isThaiText(card.word);
    final total = _cards!.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        IconButton(
          tooltip: s.exit,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context, false),
        ),
        const SizedBox(width: 4),
        for (final (i, c) in _cards!.indexed)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: switch (c.recall) {
                  Recall.forgot => Night.coral,
                  Recall.unsure || Recall.recognised => Night.outline,
                  Recall.remembered => const Color(0xFFF2B21B),
                  null =>
                    i == _shown ? scheme.onSurface : scheme.outlineVariant,
                },
              ),
            ),
          ),
        const SizedBox(width: 10),
        Text(_again ? s.oneMoreTime : '${_shown + 1}/$total',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 12),
      Text(english ? s.recallEnglish : s.recallThai,
          style: TextStyle(fontSize: 16, color: scheme.onSurfaceVariant)),
      const SizedBox(height: 14),
      Expanded(
        child: GestureDetector(
          onTap: _open ? null : _reveal,
          child: _nightCard(s, card, english),
        ),
      ),
      const SizedBox(height: 16),
      if (!_open)
        _bigButton(s.reveal, _reveal, Night.star, Night.ink)
      else if (_again)
        _bigButton(s.nextWord, _next, Night.star, Night.ink)
      else
        Row(children: [
          for (final (i, (r, label, bg, fg)) in [
            (Recall.forgot, s.rateForgot, Night.coralPaper, Night.coralInk),
            (Recall.unsure, s.rateUnsure, const Color(0xFFDDE1F8), Night.ink),
            (Recall.remembered, s.rateRemembered, Night.star, Night.ink),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _rateButton(s, card, r, label, bg, fg)),
          ],
        ]),
    ]);
  }

  Widget _nightCard(S s, _Card card, bool english) {
    final w = card.word;
    // The first letter helps when several words share the meaning.
    final hidden = english
        ? '${w[0]}${w.substring(1).replaceAll(RegExp('[a-zA-Z]'), '_')}'
        : '• • •';
    return NightCard(
      dust: StarDust(count: 22, seed: w.length),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text(card.meaning,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 32, height: 1.45, fontWeight: FontWeight.w800)),
            if (card.pos != null)
              Text(posLabel(card.pos!, s.th),
                  style: const TextStyle(fontSize: 15, color: Night.soft)),
            const SizedBox(height: 40),
            FittedBox(
              child: Text(_open ? w : hidden,
                  semanticsLabel: _open ? w : '',
                  style: TextStyle(
                    fontSize: 38,
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                    color: Night.star,
                    letterSpacing: _open || !english ? 0 : 6,
                  )),
            ),
            const SizedBox(height: 12),
            // Keeps its place, so that nothing moves when the word appears.
            Visibility(
              visible: _open,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Column(children: [
                SpeakButton(w, tooltip: s.listen, filled: true),
                if (card.example case final x?)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text.rich(
                      TextSpan(text: x.before, children: [
                        TextSpan(
                            text: x.word,
                            style: const TextStyle(
                                color: Night.star,
                                fontWeight: FontWeight.w700)),
                        TextSpan(text: x.after),
                      ]),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 17, height: 1.5, color: Night.soft),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _bigButton(String label, VoidCallback onPressed, Color bg, Color fg) =>
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          minimumSize: const Size.fromHeight(72),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        ),
        onPressed: onPressed,
        child: Text(label, style: const TextStyle(fontSize: 18)),
      );

  Widget _rateButton(
      S s, _Card card, Recall r, String label, Color bg, Color fg) {
    final days = AppScope.of(context).daysAfter(card.word, r);
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: const Size.fromHeight(72),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      onPressed: () => _rate(r),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(fontSize: 17)),
        Text(s.dueShort(days),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400)),
      ]),
    );
  }

  Widget _result() {
    final s = S.of(context);
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final cards = _cards!;
    final bright = cards.where((c) => c.recall == Recall.remembered).length;
    final more = app.dueWords.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: IconButton(
          tooltip: s.exit,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      const SizedBox(height: 8),
      Text(cards.isEmpty ? s.allBright : s.reviewDone(bright),
          style: const TextStyle(
              fontSize: 28, height: 1.4, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Expanded(
        child: ListView.separated(
          itemCount: cards.length,
          separatorBuilder: (context, i) =>
              Divider(height: 1, color: scheme.outlineVariant),
          itemBuilder: (context, i) {
            final c = cards[i];
            return InkWell(
              onTap: () => openWord(context, c.word),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(children: [
                  StarDot(
                    switch (c.recall) {
                      Recall.remembered => Memory.strong,
                      Recall.unsure => Memory.learning,
                      _ => Memory.fading,
                    },
                    size: 12,
                    onNight: Theme.of(context).brightness == Brightness.dark,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(TextSpan(
                        text: '${c.word}  ',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700),
                        children: [
                          TextSpan(
                              text: c.meaning,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w400)),
                        ])),
                  ),
                  const SizedBox(width: 8),
                  Text(s.dueShort(app.daysUntilReview(c.word)),
                      style: TextStyle(
                          fontSize: 14, color: scheme.onSurfaceVariant)),
                ]),
              ),
            );
          },
        ),
      ),
      if (!app.remindChosen && cards.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Icon(Icons.notifications_outlined, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
                child: Text(s.remindOffer,
                    style: TextStyle(
                        fontSize: 15, color: scheme.onSurfaceVariant))),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: scheme.onSurface),
              onPressed: () => turnOnReminders(context),
              child: Text(s.turnOn,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      const SizedBox(height: 12),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
        onPressed: more > 0 ? _load : () => Navigator.pop(context, true),
        child: Text(
            more > 0 ? s.reviewMore(min(more, AppState.reviewSize)) : s.goPlay),
      ),
      TextButton(
        style: TextButton.styleFrom(
            foregroundColor: scheme.onSurface,
            minimumSize: const Size.fromHeight(48)),
        onPressed: () => Navigator.pop(context, false),
        child: Text(s.done),
      ),
    ]);
  }
}
