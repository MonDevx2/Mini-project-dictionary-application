import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/outside.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../data/word_lists.dart';
import '../widgets/common.dart';
import '../widgets/found_words.dart';
import 'word_detail_page.dart';

/// The page for [text] from another app: that of the word itself, or the
/// whole text with its words ready to tap.
Future<Widget> pageFor(String text) async {
  // A page that is shared often comes as its title and its address.
  final clean = text.replaceAll(RegExp(r'https?://\S+'), '').trim();
  // Selecting a word easily takes a comma or a quote along.
  final word = clean.replaceAll(_around, '').replaceAll(RegExp(r'\s+'), ' ');
  if (word.isNotEmpty && word.length <= DictionaryDb.maxQuery) {
    try {
      final hit = await _find(word);
      if (hit != null) return WordDetailPage(word: hit.word);
    } catch (e) {
      debugPrint('Look-up error: $e');
    }
  }
  return LookUpPage(clean);
}

final _around =
    RegExp(r'^[^\p{L}\p{M}\p{N}]+|[^\p{L}\p{M}\p{N}]+$', unicode: true);

/// The entry for [word] as it is written, or for the word it is a form of.
Future<WordHit?> _find(String word) async {
  final plain = word.replaceAll('’', "'");
  final entry = await DictionaryDb.instance.lookup(plain);
  if (entry != null) return WordHit(entry.word, entry.summary, entry.isEnglish);
  final base = plain.replaceFirst(RegExp(r"'s$"), '');
  return (await DictionaryDb.instance.headwordsOf([base]))[base];
}

final _english = RegExp("[A-Za-zÀ-ÖØ-öø-ÿ]+(?:[-'’][A-Za-zÀ-ÖØ-öø-ÿ]+)*");

/// Where each word of [text] starts and ends. Thai puts no spaces between
/// words, so there the phone decides.
List<TextRange> wordsIn(String text) {
  final out = [
    for (final m in _english.allMatches(text))
      TextRange(start: m.start, end: m.end)
  ];
  final painter =
      TextPainter(text: TextSpan(text: text), textDirection: TextDirection.ltr)
        ..layout();
  for (final m in RegExp('[\u0E00-\u0E7F]+').allMatches(text)) {
    var at = m.start;
    while (at < m.end) {
      final word = painter.getWordBoundary(TextPosition(offset: at));
      final end = word.end.clamp(at + 1, m.end);
      out.add(TextRange(start: at, end: end));
      at = end;
    }
  }
  painter.dispose();
  return out..sort((a, b) => a.start - b.start);
}

/// Text from another app of which each word can be tapped, over the words in
/// it that are worth knowing.
class LookUpPage extends StatefulWidget {
  const LookUpPage(this.text, {super.key});
  final String text;

  @override
  State<LookUpPage> createState() => _LookUpPageState();
}

class _LookUpPageState extends State<LookUpPage> {
  late final String _text = widget.text.characters.length > Outside.maxText
      ? widget.text.characters.take(Outside.maxText).toString()
      : widget.text;
  late final List<TextRange> _words = wordsIn(_text);
  late final _taps = [
    for (final w in _words) TapGestureRecognizer()..onTap = () => _pick(w)
  ];

  List<WordHit> _worthKnowing = const [];

  /// Where the words of [_worthKnowing] are.
  Set<TextRange> _marked = const {};
  TextRange? _picked;
  WordHit? _hit;
  List<WordHit> _similar = const [];

  @override
  void initState() {
    super.initState();
    _read();
    if (_words.length == 1) _pick(_words.single);
  }

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _read() async {
    String plain(TextRange w) => w.textInside(_text).replaceAll('’', "'");
    try {
      final english = _words.where((w) => !isThaiText(plain(w)));
      final entries =
          await DictionaryDb.instance.headwordsOf(english.map(plain));
      final lists = await WordLists.load();
      if (!mounted) return;
      setState(() {
        _worthKnowing = lists.worthKnowing(entries.values,
            level: AppScope.read(context).gameLevel);
        _marked = {
          for (final w in english)
            if (_worthKnowing.contains(entries[plain(w)])) w
        };
      });
    } catch (e) {
      debugPrint('Look-up error: $e');
    }
  }

  Future<void> _pick(TextRange range) async {
    final word = range.textInside(_text);
    WordHit? hit;
    var similar = const <WordHit>[];
    try {
      hit = await _find(word);
      if (hit == null) {
        similar = (await DictionaryDb.instance.search(word)).hits;
      }
    } catch (e) {
      debugPrint('Look-up error: $e');
    }
    if (!mounted) return;
    setState(() {
      _picked = range;
      _hit = hit;
      _similar = similar.take(5).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.lookUpTitle), actions: [
        if (_words.isNotEmpty) SpeakButton(_text, tooltip: s.listen),
        const SizedBox(width: 8),
      ]),
      body: _words.isEmpty
          ? Center(
              child: SingleChildScrollView(
                child: EmptyState(
                    icon: Icons.translate_rounded,
                    title: s.noWordsInText,
                    subtitle: s.lookUpTip),
              ),
            )
          : LayoutBuilder(builder: (context, box) {
              final words = Expanded(
                child: SafeArea(
                  child: FoundWords(
                    tip: s.tapAWordInText,
                    picked: _picked?.textInside(_text),
                    hit: _hit,
                    similar: _similar,
                    worthKnowing: _worthKnowing,
                  ),
                ),
              );
              return box.maxHeight > box.maxWidth
                  ? Column(children: [
                      ConstrainedBox(
                        constraints:
                            BoxConstraints(maxHeight: box.maxHeight * 0.45),
                        child: _passage(s),
                      ),
                      words,
                    ])
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Expanded(child: _passage(s)), words]);
            }),
    );
  }

  Widget _passage(S s) {
    final scheme = Theme.of(context).colorScheme;
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (i, w) in _words.indexed) {
      spans.add(TextSpan(text: _text.substring(at, w.start)));
      spans.add(TextSpan(
        text: w.textInside(_text),
        recognizer: _taps[i],
        style: w == _picked
            ? TextStyle(
                color: scheme.onPrimary,
                backgroundColor: scheme.primary,
                fontWeight: FontWeight.w700)
            : _marked.contains(w)
                ? TextStyle(backgroundColor: Night.star.withValues(alpha: 0.4))
                : null,
      ));
      at = w.end;
    }
    spans.add(TextSpan(text: _text.substring(at)));
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text.rich(TextSpan(children: spans),
              style: const TextStyle(fontSize: 19, height: 1.6)),
          if (_text.length < widget.text.length)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(s.textCut(Outside.maxText),
                  style:
                      TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
            ),
        ]),
      ),
    );
  }
}
