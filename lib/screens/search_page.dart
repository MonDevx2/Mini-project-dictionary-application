import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/review.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../data/word_lists.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
import '../widgets/update_card.dart';
import 'review_page.dart';
import 'scan_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage(
      {super.key, required this.onOpenWords, required this.onOpenGames});
  final VoidCallback onOpenWords;
  final VoidCallback onOpenGames;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';
  SearchResult _result = const SearchResult([]);
  String _resultFor = '';
  bool _loading = false;
  WordLists? _lists;

  @override
  void initState() {
    super.initState();
    WordLists.load().then((l) {
      if (mounted) setState(() => _lists = l);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    setState(() {
      _query = value.trim();
      _loading = _query.isNotEmpty;
    });
    if (_query.isEmpty) return;
    // Just long enough to skip the letters of someone who types fast.
    _debounce = Timer(const Duration(milliseconds: 60), () async {
      final q = _query;
      final result = await DictionaryDb.instance.search(q);
      if (!mounted || q != _query) return;
      setState(() {
        _result = result;
        _resultFor = q;
        _loading = false;
      });
    });
  }

  void _setQuery(String q) {
    _controller.text = q;
    _controller.selection = TextSelection.collapsed(offset: q.length);
    _onChanged(q);
  }

  Future<void> _open(String word) async {
    _focus.unfocus();
    await openWord(context, word);
  }

  Future<void> _review() async {
    if (await openReview(context)) widget.onOpenGames();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Row(children: [
                Expanded(
                  child: ScreenTitle(s.appName),
                ),
                const StreakChip(),
              ]),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SearchBarDelegate(
              color: scheme.surface,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(DictionaryDb.maxQuery),
                ],
                onSubmitted: (v) {
                  if (_result.hits.isNotEmpty) _open(_result.hits.first.word);
                },
                decoration: InputDecoration(
                  hintText: s.searchHint,
                  border: _border(scheme),
                  enabledBorder: _border(scheme),
                  focusedBorder: _border(scheme),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(Icons.search_rounded, color: scheme.onSurface),
                  ),
                  suffixIcon: _query.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: IconButton(
                            tooltip: s.scanTitle,
                            icon: const Icon(Icons.photo_camera_outlined),
                            onPressed: () {
                              _focus.unfocus();
                              openScan(context);
                            },
                          ),
                        )
                      : IconButton(
                          tooltip: s.clear,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => _setQuery(''),
                        ),
                ),
              ),
            ),
          ),
          if (_query.isEmpty) _home(s) else ..._results(s),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  OutlineInputBorder _border(ColorScheme scheme) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: scheme.onSurface, width: 2),
      );

  // ---------- results ----------
  List<Widget> _results(S s) {
    final hits = _result.hits;
    if (hits.isEmpty) {
      return [
        if (_loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.search_off_rounded,
              title: s.noResults,
              subtitle: s.noResultsHint(_query),
            ),
          ),
      ];
    }
    final scheme = Theme.of(context).colorScheme;
    final note = switch (_result.correction) {
      Correction.none => null,
      Correction.inflection => s.formOf(_resultFor, hits.first.word),
      Correction.spelling => s.didYouMean(_resultFor),
    };
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.list(children: [
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(note,
                  style:
                      TextStyle(fontSize: 15, color: scheme.onSurfaceVariant)),
            ),
          _TopHit(
              hit: hits.first,
              known: _lists?[hits.first.word],
              onTap: () => _open(hits.first.word)),
          if (hits.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 4),
              child: Text(s.similarWords,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
            ),
        ]),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.separated(
          itemCount: hits.length - 1,
          separatorBuilder: (context, i) => Divider(
              height: 1, indent: 4, endIndent: 4, color: scheme.outlineVariant),
          itemBuilder: (context, i) {
            final h = hits[i + 1];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: _Highlighted(text: h.word, query: _resultFor),
              subtitle:
                  Text(h.preview, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _open(h.word),
            );
          },
        ),
      ),
    ];
  }

  // ---------- home ----------
  Widget _home(S s) {
    final app = AppScope.of(context);
    final recent = app.history.take(12).toList();
    final scheme = Theme.of(context).colorScheme;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      sliver: SliverList.list(children: [
        const UpdateCard(canHide: true, margin: EdgeInsets.only(bottom: 16)),
        _ReviewCard(
            onReview: _review,
            onOpenWords: widget.onOpenWords,
            onFindWord: _focus.requestFocus),
        const SizedBox(height: 16),
        _WordOfDayCard(lists: _lists, onOpen: _open),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: Text(s.recent,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700))),
            TextButton(
                onPressed: () => AppScope.read(context).clearHistory(),
                child: Text(s.clear)),
          ]),
          Wrap(spacing: 8, children: [
            for (final w in recent)
              ActionChip(
                backgroundColor: scheme.secondaryContainer,
                side: BorderSide.none,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                label: Text(w,
                    style: TextStyle(fontSize: 15, color: scheme.onSurface)),
                onPressed: () => _open(w),
              ),
          ]),
        ],
      ]),
    );
  }
}

/// The best match, large.
class _TopHit extends StatelessWidget {
  const _TopHit({required this.hit, required this.known, required this.onTap});
  final WordHit hit;
  final GameWord? known;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return NightCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 16),
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(hit.word,
                  style: const TextStyle(
                      fontSize: 28, height: 1.4, fontWeight: FontWeight.w800)),
              Text(hit.preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16)),
              if (known case final k?)
                Text('${posLabel(k.pos, s.th)} · ${s.levelName(k.level)}',
                    style: const TextStyle(fontSize: 14, color: Night.soft)),
            ]),
          ),
          SpeakButton(hit.word, tooltip: s.listen),
        ]),
      ),
    );
  }
}

/// What to do today with the saved words: review them, or start saving.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard(
      {required this.onReview,
      required this.onOpenWords,
      required this.onFindWord});
  final VoidCallback onReview;
  final VoidCallback onOpenWords;
  final VoidCallback onFindWord;

  static const _spots = [
    Offset(0.40, 0.12),
    Offset(0.17, 0.38),
    Offset(0.84, 0.10),
    Offset(0.60, 0.36),
    Offset(0.80, 0.62),
  ];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final due = app.dueWords;
    final words = [
      ...due.take(3),
      ...app.favorites.where((w) => !due.contains(w)),
      ...due.skip(3),
    ].take(5).toList();
    final next = app.favorites
        .map(app.daysUntilReview)
        .fold<int?>(null, (a, b) => a == null || b < a ? b : a);
    final (title, hint, button, action) = words.isEmpty
        ? (s.noWordsYet, s.noWordsYetHint, s.findWord, onFindWord)
        : due.isNotEmpty
            ? (
                s.wordsFading(due.length),
                s.reviewTime(due.length),
                s.startReview,
                onReview
              )
            : (s.allBright, s.nextReview(next!), s.navWords, onOpenWords);
    return NightCard(
      dust: const StarDust(count: 24, seed: 4),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (words.isNotEmpty)
              SizedBox(
                height: 168,
                child: StarMap(
                  labelWidth: 100,
                  stars: [
                    for (final (i, w) in words.indexed)
                      MapStar(w, _spots[i], StarDot(app.memoryOf(w)),
                          bold: app.memoryOf(w) != Memory.fading,
                          color: app.memoryOf(w) == Memory.fading
                              ? Night.soft
                              : Colors.white),
                  ],
                  lines: [
                    for (final (a, b) in const [(0, 1), (0, 3), (3, 2), (3, 4)])
                      if (a < words.length && b < words.length)
                        MapLine(a, b, Night.line),
                  ],
                ),
              ),
            Text(title,
                style: const TextStyle(
                    fontSize: 24, height: 1.4, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(hint, style: const TextStyle(fontSize: 15, color: Night.soft)),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor:
                    words.isNotEmpty && due.isEmpty ? Night.raised : null,
                foregroundColor:
                    words.isNotEmpty && due.isEmpty ? Colors.white : null,
              ),
              onPressed: action,
              child: Text(button),
            ),
          ],
        ),
      ),
    );
  }
}

class _WordOfDayCard extends StatefulWidget {
  const _WordOfDayCard({required this.lists, required this.onOpen});
  final WordLists? lists;
  final void Function(String) onOpen;

  @override
  State<_WordOfDayCard> createState() => _WordOfDayCardState();
}

class _WordOfDayCardState extends State<_WordOfDayCard> {
  /// Set once the user asks for another word.
  GameWord? _random;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final lists = widget.lists;
    if (lists == null) return const SizedBox(height: 132);
    final w = _random ?? lists.wordOfDay(AppState.clock());
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onOpen(w.word),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(_random == null ? s.wordOfDay : s.randomWord,
                    style: TextStyle(
                        fontSize: 13, color: scheme.onSurfaceVariant)),
              ),
              IconButton(
                tooltip: s.randomWord,
                icon: const Icon(Icons.casino_outlined),
                onPressed: () => setState(() => _random = lists.random()),
              ),
            ]),
            Row(children: [
              Expanded(
                child: Text(w.word,
                    style: const TextStyle(
                        fontSize: 26,
                        height: 1.4,
                        fontWeight: FontWeight.w800)),
              ),
              SpeakButton(w.word, tooltip: s.listen, filled: true),
            ]),
            Text.rich(TextSpan(
                text: w.meaning,
                style: const TextStyle(fontSize: 16),
                children: [
                  TextSpan(
                      text:
                          '  ${posLabel(w.pos, s.th)} · ${s.levelName(w.level)}',
                      style: TextStyle(
                          fontSize: 14, color: scheme.onSurfaceVariant)),
                ])),
          ]),
        ),
      ),
    );
  }
}

class _SearchBarDelegate extends SliverPersistentHeaderDelegate {
  _SearchBarDelegate({required this.child, required this.color});
  final Widget child;
  final Color color;

  @override
  double get minExtent => 80;
  @override
  double get maxExtent => 80;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    // Fills the whole height, also around a field made low by small text.
    return Container(
      color: color,
      alignment: Alignment.center,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SearchBarDelegate old) =>
      old.child != child || old.color != color;
}

class _Highlighted extends StatelessWidget {
  const _Highlighted({required this.text, required this.query});
  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final primary = Theme.of(context).colorScheme.primary;
    final n = query.length;
    if (n == 0 ||
        n > text.length ||
        text.substring(0, n).toLowerCase() != query.toLowerCase()) {
      return Text(text);
    }
    return Text.rich(TextSpan(children: [
      TextSpan(
          text: text.substring(0, n),
          style: style.copyWith(color: primary, fontWeight: FontWeight.w700)),
      TextSpan(text: text.substring(n)),
    ]));
  }
}
