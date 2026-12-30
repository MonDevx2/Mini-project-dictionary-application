import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/tts.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../games/game_fx.dart';
import '../widgets/common.dart';

class WordDetailPage extends StatefulWidget {
  const WordDetailPage({super.key, required this.word});
  final String word;

  @override
  State<WordDetailPage> createState() => _WordDetailPageState();
}

class _WordDetailPageState extends State<WordDetailPage> {
  late final Future<WordEntry?> _entry;

  @override
  void initState() {
    super.initState();
    _entry = DictionaryDb.instance.lookup(widget.word).then((e) {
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
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fav = app.isFavorite(e.word);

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
              tooltip: s.share,
              icon: const Icon(Icons.share_outlined),
              onPressed: () => SharePlus.instance
                  .share(ShareParams(text: _shareText(e), subject: e.word)),
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TagPill(e.isEnglish ? 'English → ไทย' : 'ไทย → English',
                    color: scheme.primary),
                const SizedBox(height: 10),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.8, end: 1),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutBack,
                  builder: (context, v, child) => Transform.scale(
                      scale: v, alignment: Alignment.centerLeft, child: child),
                  child: SelectableText(e.word,
                      style: text.displaySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface)),
                ),
                const SizedBox(height: 4),
                Text(s.senseCount(e.senses.length),
                    style: TextStyle(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 16),
                Row(children: [
                  _ActionButton(
                    label: s.listen,
                    child: SpeakButton(e.word, tooltip: s.listen, filled: true),
                  ),
                  _ActionButton(
                    label: fav ? s.saved : s.save,
                    child: IconButton.filledTonal(
                      isSelected: fav,
                      tooltip: fav ? s.saved : s.save,
                      icon: const Icon(Icons.star_outline_rounded),
                      selectedIcon: const Icon(Icons.star_rounded),
                      onPressed: () {
                        final added = app.toggleFavorite(e.word);
                        showToast(
                            context,
                            added
                                ? s.addedToSaved(e.word)
                                : s.removedFromSaved(e.word));
                      },
                    ),
                  ),
                  _ActionButton(
                    label: s.copy,
                    child: IconButton.filledTonal(
                      tooltip: s.copy,
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: _shareText(e)));
                        if (context.mounted) showToast(context, s.copied);
                      },
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          sliver: SliverList.list(children: [
            for (final (gi, g) in groups.entries.indexed)
              FadeSlideIn(
                  delay: Duration(milliseconds: 80 + min(gi, 6) * 70),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
                          child: Text(
                            g.key.isEmpty ? s.meanings : posLabel(g.key, s.th),
                            style: text.titleMedium?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600),
                          ),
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
                                      color: scheme.outlineVariant
                                          .withValues(alpha: 0.5)),
                                _SenseTile(index: i + 1, sense: sense),
                              ],
                            ]),
                          ),
                        ),
                      ])),
          ]),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.child, required this.label});
  final Widget child;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 20),
      child: Column(children: [
        child,
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ]),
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
                        style: text.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w500)),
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
                          left: BorderSide(color: scheme.tertiary, width: 3)),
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
                  : scheme.secondaryContainer.withValues(alpha: 0.5),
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
