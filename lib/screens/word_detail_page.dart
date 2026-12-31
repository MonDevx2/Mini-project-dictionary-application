import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/review.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../data/sentences.dart';
import '../data/word_lists.dart';
import '../games/constellation_game.dart';
import '../games/games_hub_page.dart' show openGame;
import '../widgets/common.dart';
import '../widgets/examples.dart';
import '../widgets/night.dart';

class WordDetailPage extends StatefulWidget {
  const WordDetailPage({super.key, required this.word});
  final String word;

  @override
  State<WordDetailPage> createState() => _WordDetailPageState();
}

class _WordDetailPageState extends State<WordDetailPage> {
  late final Future<WordEntry?> _entry;
  WordLists? _lists;
  List<Sentence> _examples = const [];

  @override
  void initState() {
    super.initState();
    _entry = DictionaryDb.instance.lookup(widget.word).then((e) async {
      _lists = await WordLists.load();
      if (e != null && e.isEnglish) {
        _examples = (await Sentences.load()).of(e.word);
      }
      if (e != null && mounted) AppScope.read(context).addHistory(e.word);
      return e;
    });
  }

  @override
  void dispose() {
    Tts.instance.stop();
    super.dispose();
  }

  String _shareText(WordEntry e) {
    final b = StringBuffer('${e.word}\n');
    for (final (i, sense) in e.senses.take(8).indexed) {
      final pos = sense.partOfSpeech == null ? '' : ' (${sense.partOfSpeech})';
      b.writeln('${i + 1}.$pos ${sense.translation}');
    }
    return b.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: FutureBuilder<WordEntry?>(
        future: _entry,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final e = snap.data;
          if (e == null) {
            return Scaffold(
              appBar: AppBar(),
              body: EmptyState(
                  icon: Icons.search_off_rounded,
                  title: s.notFound,
                  subtitle: widget.word),
            );
          }
          return _content(context, s, e);
        },
      ),
    );
  }

  Widget _content(BuildContext context, S s, WordEntry e) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final known = _lists?[e.word];
    final group = _lists?.groupOf(e.word);
    final facts = [
      ...e.partsOfSpeech.take(3).map((p) => posLabel(p, s.th)),
      if (known != null) s.levelName(known.level),
    ].join(' · ');

    // Group senses by part of speech, keeping first-seen order.
    final groups = <String, List<Sense>>{};
    for (final sense in e.senses) {
      groups.putIfAbsent(sense.partOfSpeech ?? '', () => []).add(sense);
    }

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          actions: [
            IconButton(
              tooltip: s.copy,
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _shareText(e)));
                if (context.mounted) showToast(context, s.copied);
              },
            ),
            IconButton(
              tooltip: s.share,
              icon: const Icon(Icons.share_outlined),
              onPressed: () => SharePlus.instance
                  .share(ShareParams(text: _shareText(e), subject: e.word)),
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          sliver: SliverList.list(children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(e.word,
                        style: TextStyle(
                            fontSize: e.word.length > 11 ? 32 : 42,
                            height: 1.3,
                            fontWeight: FontWeight.w800)),
                    if (facts.isNotEmpty)
                      Text(facts,
                          style: TextStyle(
                              fontSize: 14, color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _BigSpeakButton(e.word),
            ]),
            const SizedBox(height: 16),
            _MemoryStrip(e.word),
            for (final (gi, g) in groups.entries.indexed) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                child: Text(g.key.isEmpty ? s.meanings : posLabel(g.key, s.th),
                    style: text.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(children: [
                    for (final (i, sense) in g.value.indexed) ...[
                      if (i > 0)
                        Divider(
                            height: 1,
                            indent: 56,
                            color: scheme.outlineVariant),
                      _SenseTile(index: i + 1, sense: sense),
                    ],
                  ]),
                ),
              ),
              if (gi == 0) ...[
                if (_examples.isNotEmpty) ExamplesCard(_examples),
                if (group != null) ...[
                  const SizedBox(height: 16),
                  _StarCard(group),
                ],
              ],
            ],
          ]),
        ),
      ],
    );
  }
}

class _BigSpeakButton extends StatelessWidget {
  const _BigSpeakButton(this.word);
  final String word;

  @override
  Widget build(BuildContext context) {
    final rate = AppScope.of(context).speechRate;
    return ValueListenableBuilder<String?>(
      valueListenable: Tts.instance.speaking,
      builder: (context, speaking, _) => IconButton(
        tooltip: S.of(context).listen,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(56),
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? Night.raised
              : Night.ink,
          foregroundColor: Night.star,
        ),
        iconSize: 26,
        icon: Icon(
            speaking == word ? Icons.stop_rounded : Icons.volume_up_rounded),
        onPressed: () => speaking == word
            ? Tts.instance.stop()
            : Tts.instance.speak(word, rate: rate),
      ),
    );
  }
}

/// Whether the word is kept, how it stands, and when it comes back.
class _MemoryStrip extends StatelessWidget {
  const _MemoryStrip(this.word);
  final String word;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final card = app.cardOf(word);
    final kept = card != null;
    final chance = app.chanceOf(word);
    void toggle() {
      final added = app.toggleFavorite(word);
      showToast(
          context, added ? s.addedToSaved(word) : s.removedFromSaved(word));
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(children: [
        if (kept) ...[
          StarDot(app.memoryOf(word),
              size: 11,
              onNight: Theme.of(context).brightness == Brightness.dark),
          const SizedBox(width: 8),
        ],
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kept ? s.timesReviewed(card.reviews) : s.notKept,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(
                kept
                    ? [
                        s.nextReview(app.daysUntilReview(word)),
                        if (chance != null) s.chanceNow(chance),
                      ].join(' · ')
                    : s.notKeptHint,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
          ]),
        ),
        const SizedBox(width: 8),
        kept
            ? OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: scheme.onSurface,
                  side: BorderSide(color: scheme.onSurface, width: 2),
                  textStyle: const TextStyle(
                      fontFamily: 'LINESeedSansTH',
                      fontSize: 15,
                      fontWeight: FontWeight.w700),
                ),
                onPressed: toggle,
                child: Text(s.kept),
              )
            : FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: toggle,
                child: Text(s.keep),
              ),
      ]),
    );
  }
}

/// The word in the middle of the words close to it and opposite to it.
class _StarCard extends StatelessWidget {
  const _StarCard(this.group);
  final StarGroup group;

  static const _same = [
    Offset(0.17, 0.20),
    Offset(0.52, 0.05),
    Offset(0.85, 0.26),
  ];
  static const _opposite = [Offset(0.19, 0.76), Offset(0.81, 0.78)];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final same = group.same.take(_same.length).toList();
    final opposite = group.opposite.take(_opposite.length).toList();
    Widget dot(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color));
    Widget key(Color color, String label) => Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            dot(color, 9),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(fontSize: 13, color: Night.soft)),
          ]),
        );
    return NightCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.starsOf(group.word),
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Wrap(children: [
            key(Night.star, s.closeInMeaning),
            if (opposite.isNotEmpty) key(Night.coral, s.oppositeMeaning),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            height: 270,
            child: StarMap(
              fontSize: 16,
              onTap: (w) {
                if (w != group.word) openWord(context, w);
              },
              stars: [
                MapStar(group.word, const Offset(0.5, 0.48),
                    const StarDot(Memory.strong, size: 24)),
                for (final (i, w) in same.indexed)
                  MapStar(w, _same[i], dot(Night.star, 12)),
                for (final (i, w) in opposite.indexed)
                  MapStar(w, _opposite[i], dot(Night.coral, 12),
                      color: const Color(0xFFFFC9BF)),
              ],
              lines: [
                for (var i = 0; i < same.length; i++)
                  MapLine(0, 1 + i, Night.star.withValues(alpha: 0.7)),
                for (var i = 0; i < opposite.length; i++)
                  MapLine(0, 1 + same.length + i, Night.coral, dashed: true),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () =>
                openGame(context, ConstellationGame(word: group.word)),
            child: Text(s.playFromWord),
          ),
        ]),
      ),
    );
  }
}

class _SenseTile extends StatelessWidget {
  const _SenseTile({required this.index, required this.sense});
  final int index;
  final Sense sense;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: scheme.primaryContainer,
            child: Text('$index',
                style: text.labelMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: SelectableText(sense.translation,
                        style: text.titleMedium?.copyWith(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  if (sense.translation.isNotEmpty)
                    SpeakButton(sense.translation, tooltip: s.listen),
                ]),
                if (sense.definition != null)
                  _Line(label: s.definition, value: sense.definition!),
                if (sense.example != null)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border(
                          left: BorderSide(color: scheme.outline, width: 3)),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Text('“${sense.example!}”',
                            style: text.bodyMedium
                                ?.copyWith(fontStyle: FontStyle.italic)),
                      ),
                      SpeakButton(sense.example!),
                    ]),
                  ),
                if (sense.classifier != null)
                  _Line(label: s.classifier, value: sense.classifier!),
                _WordChips(label: s.related, words: sense.relatedTranslations),
                _WordChips(label: s.synonyms, words: sense.synonyms),
                _WordChips(
                    label: s.antonyms, words: sense.antonyms, antonym: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text.rich(TextSpan(children: [
        TextSpan(
            text: '$label  ',
            style: TextStyle(
                color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
        TextSpan(text: value),
      ])),
    );
  }
}

/// Tappable related words; tapping one opens it if it is in the dictionary.
class _WordChips extends StatelessWidget {
  const _WordChips(
      {required this.label, required this.words, this.antonym = false});
  final String label;
  final List<String> words;
  final bool antonym;

  @override
  Widget build(BuildContext context) {
    if (words.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('$label ',
              style: TextStyle(
                  color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
          for (final w in words)
            ActionChip(
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: antonym
                  ? scheme.errorContainer.withValues(alpha: 0.4)
                  : scheme.secondaryContainer,
              side: BorderSide.none,
              label: Text(w),
              onPressed: () async {
                final found = await DictionaryDb.instance.lookup(w);
                if (!context.mounted) return;
                if (found != null) {
                  openWord(context, found.word);
                } else {
                  showToast(context, '${S.of(context).notFound}: $w');
                }
              },
            ),
        ],
      ),
    );
  }
}
