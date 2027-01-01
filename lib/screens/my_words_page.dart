import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/review.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/dictionary_db.dart';
import '../data/word_lists.dart';
import '../games/games_hub_page.dart' show PillTabs;
import '../widgets/common.dart';
import '../widgets/night.dart';
import 'review_page.dart';

/// Saved words as a night sky (or a list): the better a word is remembered,
/// the brighter its star.
class MyWordsPage extends StatefulWidget {
  const MyWordsPage(
      {super.key, required this.onFindWord, required this.onOpenGames});
  final VoidCallback onFindWord;
  final VoidCallback onOpenGames;

  @override
  State<MyWordsPage> createState() => _MyWordsPageState();
}

class _MyWordsPageState extends State<MyWordsPage> {
  bool _list = false;
  Memory? _only;
  String _filter = '';
  bool _alphabetical = false;
  String? _selected;
  WordLists? _lists;
  final _meanings = <String, String>{};
  final _asked = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadMeanings(AppScope.of(context).favorites);
  }

  Future<void> _loadMeanings(List<String> words) async {
    final missing = words.where(_asked.add).toList();
    if (missing.isEmpty) return;
    final lists = await WordLists.load();
    final found = await DictionaryDb.instance.meaningsOf(missing);
    if (!mounted) return;
    setState(() {
      _lists = lists;
      _meanings.addAll(found);
    });
  }

  Future<void> _review() async {
    if (await openReview(context)) widget.onOpenGames();
  }

  Future<void> _clear() async {
    final s = S.of(context);
    if (!await confirmDelete(context, s.clearSavedQ) || !mounted) return;
    AppScope.read(context).clearFavorites();
    showToast(context, s.allCleared);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final all = app.favorites;
    final words = [
      for (final w in all)
        if ((_only == null || app.memoryOf(w) == _only) &&
            (!_list || _matches(w)))
          w
    ];
    if (_list && _alphabetical) {
      words.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    }
    return NightScaffold(
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Row(children: [
              Expanded(
                child: ScreenTitle(s.navWords),
              ),
              if (all.isNotEmpty)
                SizedBox(
                  width: 168,
                  child: PillTabs(
                    labels: [s.viewSky, s.viewList],
                    index: _list ? 1 : 0,
                    onSelect: (i) => setState(() => _list = i == 1),
                  ),
                ),
            ]),
          ),
          if (all.isEmpty)
            Expanded(child: _empty(s))
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                for (final (i, m) in const [
                  Memory.strong,
                  Memory.learning,
                  Memory.fading
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _statusTile(s, app, m)),
                ],
              ]),
            ),
            if (_list) _listTools(s),
            Expanded(
              child: _list ? _wordList(s, app, words) : _sky(app, words),
            ),
            if (!_list) _panel(s, app),
          ],
        ]),
      ),
    );
  }

  bool _matches(String w) {
    final f = _filter.toLowerCase();
    return w.toLowerCase().contains(f) || (_meanings[w] ?? '').contains(f);
  }

  Widget _empty(S s) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(children: [
            const SizedBox(
              width: 220,
              height: 130,
              child: StarMap(labelWidth: 40, stars: [
                MapStar('', Offset(0.1, 0.7), StarDot(Memory.fading)),
                MapStar('', Offset(0.4, 0.2), StarDot(Memory.strong)),
                MapStar('', Offset(0.68, 0.55), StarDot(Memory.learning)),
                MapStar('', Offset(0.92, 0.12), StarDot(Memory.fading)),
              ], lines: [
                MapLine(0, 1, Night.line),
                MapLine(1, 2, Night.line),
                MapLine(2, 3, Night.line),
              ]),
            ),
            const SizedBox(height: 16),
            Text(s.noWordsYet,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s.noWordsYetHint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: Night.soft)),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(200, 54)),
              onPressed: widget.onFindWord,
              child: Text(s.findWord),
            ),
          ]),
        ),
      );

  Widget _statusTile(S s, AppState app, Memory m) {
    final count = app.favorites.where((w) => app.memoryOf(w) == m).length;
    final on = _only == m;
    final (label, color) = switch (m) {
      Memory.strong => (s.memStrong, Night.star),
      Memory.learning => (s.memLearning, Night.dimStar),
      Memory.fading => (s.memFading, Colors.white),
    };
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: () => setState(() => _only = on ? null : m),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: BoxDecoration(
            color: Night.panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? color : Night.panel, width: 2),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$count',
                style: TextStyle(
                    fontSize: 24,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: color)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  // ---------- sky ----------
  static const _perGroup = 5;

  /// Star positions and the lines between them; groups take turns.
  static const _shapes = [
    (
      [
        Offset(0.17, 0.20),
        Offset(0.48, 0.38),
        Offset(0.82, 0.18),
        Offset(0.27, 0.76),
        Offset(0.72, 0.72),
      ],
      [(0, 1), (1, 2), (1, 3), (1, 4)]
    ),
    (
      [
        Offset(0.80, 0.16),
        Offset(0.46, 0.24),
        Offset(0.17, 0.48),
        Offset(0.55, 0.62),
        Offset(0.84, 0.82),
      ],
      [(0, 1), (1, 2), (1, 3), (3, 4)]
    ),
    (
      [
        Offset(0.22, 0.14),
        Offset(0.40, 0.48),
        Offset(0.80, 0.30),
        Offset(0.20, 0.84),
        Offset(0.74, 0.74),
      ],
      [(0, 1), (1, 2), (1, 3), (2, 4)]
    ),
  ];

  /// Words with a shared meaning first go together, then the rest in order.
  static List<List<String>> _constellations(
      List<String> words, Map<String, Set<String>> linked) {
    final left = {...words};
    final groups = <List<String>>[];
    final loose = <String>[];
    for (final w in words) {
      if (!left.remove(w)) continue;
      final links = linked[w];
      final near = links == null
          ? const <String>[]
          : left.where(links.contains).toList();
      if (near.isEmpty) {
        loose.add(w);
        continue;
      }
      final group = [w, ...near.take(_perGroup - 1)];
      // The first word has the most links, so it goes in the middle.
      if (group.length > 1) group.insert(1, group.removeAt(0));
      left.removeAll(group);
      groups.add(group);
    }
    for (final w in loose) {
      final open =
          groups.where((g) => g.length < _perGroup).firstOrNull ?? <String>[];
      if (open.isEmpty) groups.add(open);
      open.add(w);
    }
    return groups;
  }

  /// For each word that shares its meaning with another one: which ones.
  Map<String, Set<String>> _links(List<String> words) {
    final all = {...words};
    final links = <String, Set<String>>{};
    for (final a in words) {
      for (final b in _lists?.groupOf(a)?.same ?? const <String>[]) {
        if (!all.contains(b)) continue;
        links.putIfAbsent(a, () => {}).add(b);
        links.putIfAbsent(b, () => {}).add(a);
      }
    }
    return links;
  }

  Widget _sky(AppState app, List<String> words) {
    final linked = _links(words);
    final groups = _constellations(words, linked);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
      itemCount: groups.length,
      itemBuilder: (context, i) {
        final group = groups[i];
        final (spots, lines) = _shapes[i % _shapes.length];
        return SizedBox(
          height: group.length <= 3 ? 170 : 225,
          child: StarMap(
            selected: _selected,
            onTap: (w) => setState(() => _selected = _selected == w ? null : w),
            stars: [
              for (final (j, w) in group.indexed)
                MapStar(w, spots[j], StarDot(app.memoryOf(w)),
                    color: app.memoryOf(w) == Memory.fading
                        ? Night.soft
                        : Colors.white),
            ],
            lines: [
              for (final (a, b) in lines)
                if (a < group.length && b < group.length)
                  linked[group[a]]?.contains(group[b]) ?? false
                      ? MapLine(a, b, Night.star.withValues(alpha: 0.7))
                      : MapLine(a, b, Night.raised),
            ],
          ),
        );
      },
    );
  }

  /// The chosen star, or how many words need a review.
  Widget _panel(S s, AppState app) {
    final w = app.isFavorite(_selected ?? '') ? _selected : null;
    final due = app.dueWords.length;
    final next = app.favorites.map(app.daysUntilReview).fold(999, _smaller);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: w == null ? null : () => openWord(context, w),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Night.ink),
              child: Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text:
                              w ?? (due > 0 ? s.wordsFading(due) : s.allBright),
                          style: const TextStyle(
                              fontSize: 18,
                              height: 1.4,
                              fontWeight: FontWeight.w800),
                          children: [
                            if (w != null)
                              TextSpan(
                                  text: '  ${_meanings[w] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w400)),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                          w != null
                              ? s.nextReview(app.daysUntilReview(w))
                              : due > 0
                                  ? s.reviewTime(due)
                                  : s.nextReview(next),
                          style: const TextStyle(
                              fontSize: 14, color: Color(0xFF5A5E85))),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (w != null)
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.arrow_forward_rounded, color: Night.ink),
                  )
                else if (due > 0)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Night.ink,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(96, 48),
                    ),
                    onPressed: _review,
                    child: Text(s.reviewAction),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  static int _smaller(int a, int b) => a < b ? a : b;

  // ---------- list ----------
  Widget _listTools(S s) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
        child: Row(children: [
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => _filter = v.trim()),
              decoration: InputDecoration(
                hintText: s.filter,
                prefixIcon: const Icon(Icons.filter_list_rounded),
                isDense: true,
              ),
            ),
          ),
          IconButton(
            tooltip: _alphabetical ? s.sortNewest : s.sortAz,
            icon: Icon(_alphabetical
                ? Icons.schedule_rounded
                : Icons.sort_by_alpha_rounded),
            onPressed: () => setState(() => _alphabetical = !_alphabetical),
          ),
          IconButton(
            tooltip: s.clearAll,
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _clear,
          ),
        ]),
      );

  Widget _wordList(S s, AppState app, List<String> words) => ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        itemCount: words.length,
        itemBuilder: (context, i) {
          final w = words[i];
          return SwipeToDelete(
            key: ValueKey('mine-$w'),
            onDelete: () {
              final pos = app.favorites.indexOf(w);
              app.removeFavorite(w);
              showToast(context, s.deleted(w),
                  actionLabel: s.undo,
                  onAction: () => app.restoreFavorite(w, pos));
            },
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(8, 0, 4, 0),
              leading: StarDot(app.memoryOf(w)),
              title: Text(w,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              subtitle: Text(_meanings[w] ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Night.soft)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(s.dueShort(app.daysUntilReview(w)),
                    style: const TextStyle(fontSize: 13, color: Night.soft)),
                SpeakButton(w, tooltip: s.listen),
              ]),
              onTap: () => openWord(context, w),
            ),
          );
        },
      );
}
