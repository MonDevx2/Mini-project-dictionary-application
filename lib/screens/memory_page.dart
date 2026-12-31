import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/dictionary_db.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';

/// What the reviews say about the user's memory, and what comes next.
class MemoryPage extends StatefulWidget {
  const MemoryPage({super.key});

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  static const _shown = 5;

  Map<String, String> _meanings = const {};

  @override
  void initState() {
    super.initState();
    DictionaryDb.instance
        .meaningsOf(AppScope.read(context).hardWords.take(_shown))
        .then((m) {
      if (mounted) setState(() => _meanings = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final hard = app.hardWords.take(_shown).toList();
    return Scaffold(
      appBar: AppBar(title: Text(s.memoryTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _recall(s, app),
          const SizedBox(height: 12),
          _Panel(s.nextDays, child: _Week(app.dueByDay(7))),
          if (hard.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Panel(
              s.hardWords,
              child: Column(children: [
                for (final w in hard)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: StarDot(app.memoryOf(w),
                        onNight:
                            Theme.of(context).brightness == Brightness.dark),
                    title: Text(w,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                    subtitle: Text(_meanings[w] ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(s.timesForgotten(app.cardOf(w)!.lapses)),
                    onTap: () => openWord(context, w),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _recall(S s, AppState app) {
    final (:reviews, :remembered) = app.recall;
    if (reviews == 0) {
      return _Panel(s.noReviewsYet, child: Text(s.noReviewsYetHint));
    }
    return _Panel(
      s.rememberedOf(reviews),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${(remembered / reviews * 100).round()}%',
            style: const TextStyle(
                fontSize: 52, height: 1.2, fontWeight: FontWeight.w800)),
        Text(s.paceNote(app.pace)),
      ]),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(this.title, {required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            child,
          ]),
        ),
      );
}

/// A bar for each day with the number of words that are due.
class _Week extends StatelessWidget {
  const _Week(this.words);
  final List<int> words;

  static const _height = 84.0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final today = AppState.clock();
    final most = max(1, words.reduce(max));
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final (i, n) in words.indexed)
        Expanded(
          child: MergeSemantics(
            child: Column(children: [
              FittedBox(
                child: Text('$n',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: n == 0 ? scheme.onSurfaceVariant : null)),
              ),
              const SizedBox(height: 4),
              Container(
                height: max(3, _height * n / most),
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: n == 0 ? scheme.outlineVariant : Night.star,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                child: Text(
                    i == 0 ? s.dueShort(0) : s.weekday(today.weekday + i),
                    style: TextStyle(
                        fontSize: 13, color: scheme.onSurfaceVariant)),
              ),
            ]),
          ),
        ),
    ]);
  }
}
