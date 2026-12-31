import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import 'common.dart';

/// What the word that was tapped means, over the words around it that are
/// worth knowing.
class FoundWords extends StatelessWidget {
  const FoundWords({
    super.key,
    required this.tip,
    required this.picked,
    required this.hit,
    required this.worthKnowing,
    this.similar = const [],
  });

  /// Shown until a word is picked.
  final String tip;
  final String? picked;

  /// The entry for [picked]; null when the dictionary has none.
  final WordHit? hit;
  final List<WordHit> worthKnowing;

  /// Words spelled almost like [picked].
  final List<WordHit> similar;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget line(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8), child: Text(text));
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(text,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (picked == null)
          line(tip)
        else if (hit case final hit?)
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: WordRow(hit, big: true),
          )
        else ...[
          line(s.notInDictionary(picked!)),
          if (similar.isNotEmpty) heading(s.similarWords),
          for (final hit in similar) WordRow(hit),
        ],
        if (worthKnowing.isNotEmpty)
          heading(s.worthKnowing(worthKnowing.length)),
        for (final hit in worthKnowing) WordRow(hit),
      ],
    );
  }
}

/// A word with its meaning, a voice and a button to keep it.
class WordRow extends StatelessWidget {
  const WordRow(this.hit, {super.key, this.big = false});
  final WordHit hit;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final kept = app.isFavorite(hit.word);
    return ListTile(
      contentPadding: EdgeInsets.fromLTRB(big ? 16 : 4, 0, big ? 8 : 0, 0),
      title: Text(hit.word,
          style: TextStyle(
              fontSize: big ? 24 : 17,
              fontWeight: big ? FontWeight.w800 : FontWeight.w700)),
      subtitle: Text(hit.preview,
          maxLines: big ? 2 : 1, overflow: TextOverflow.ellipsis),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        SpeakButton(hit.word, tooltip: s.listen),
        IconButton(
          tooltip: kept ? s.kept : s.keep,
          isSelected: kept,
          selectedIcon: const Icon(Icons.star_rounded, color: Night.star),
          icon: const Icon(Icons.star_outline_rounded),
          onPressed: () => app.toggleFavorite(hit.word),
        ),
      ]),
      onTap: () => openWord(context, hit.word),
    );
  }
}
