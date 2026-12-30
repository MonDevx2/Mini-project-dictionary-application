import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../widgets/common.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.onOpenPractice});
  final VoidCallback onOpenPractice;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';
  List<WordHit> _hits = const [];
  bool _loading = false;
  late Future<WordEntry?> _wordOfDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _wordOfDay = DictionaryDb.instance
        .randomEntry(seed: now.year * 10000 + now.month * 100 + now.day);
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
    _debounce = Timer(const Duration(milliseconds: 180), () async {
      final q = _query;
      final hits = await DictionaryDb.instance.search(q);
      if (!mounted || q != _query) return;
      setState(() {
        _hits = hits;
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

  Future<void> _openRandom() async {
    final e = await DictionaryDb.instance.randomEntry();
    if (e != null && mounted) _open(e.word);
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
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.appName,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        Text(s.appTagline,
                            style: TextStyle(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: s.randomWord,
                    onPressed: _openRandom,
                    icon: const Icon(Icons.casino_outlined),
                  ),
                ],
              ),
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
                onSubmitted: (v) {
                  if (_hits.isNotEmpty) _open(_hits.first.word);
                },
                decoration: InputDecoration(
                  hintText: s.searchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => _setQuery(''),
                        ),
                ),
              ),
            ),
          ),
          if (_query.isEmpty)
            ..._dashboard(context, s)
          else
            ..._results(context, s),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  List<Widget> _results(BuildContext context, S s) {
    if (_loading && _hits.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        )
      ];
    }
    if (_hits.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.search_off_rounded,
            title: s.noResults,
            subtitle: s.noResultsHint(_query),
          ),
        )
      ];
    }
    final scheme = Theme.of(context).colorScheme;
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        sliver: SliverList.builder(
          itemCount: _hits.length,
          itemBuilder: (context, i) {
            final h = _hits[i];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.secondaryContainer,
                foregroundColor: scheme.onSecondaryContainer,
                child: Text(h.isEnglish ? 'EN' : 'TH',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
              ),
              title: _Highlighted(text: h.word, query: _query),
              subtitle: Text(h.preview,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(h.word),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _dashboard(BuildContext context, S s) {
    final app = AppScope.of(context);
    final recent = app.history.take(12).toList();
    final text = Theme.of(context).textTheme;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        sliver: SliverList.list(children: [
          _WordOfDayCard(future: _wordOfDay, onOpen: _open),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: _StatTile(
                    icon: Icons.star_rounded,
                    value: '${app.favoriteCount}',
                    label: s.statsSaved)),
            const SizedBox(width: 12),
            Expanded(
                child: _StatTile(
                    icon: Icons.history_rounded,
                    value: '${app.historyCount}',
                    label: s.statsSearched)),
          ]),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              leading: const Icon(Icons.school_rounded),
              title: Text(s.startPractice),
              trailing: const Icon(Icons.arrow_forward),
              onTap: widget.onOpenPractice,
            ),
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                  child: Text(s.recent,
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600))),
              TextButton(
                  onPressed: () => AppScope.read(context).clearHistory(),
                  child: Text(s.clear)),
            ]),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final w in recent)
                  ActionChip(
                    avatar: const Icon(Icons.history, size: 18),
                    label: Text(w),
                    onPressed: () => _open(w),
                  ),
              ],
            ),
          ],
        ]),
      ),
    ];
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
    return Container(
      color: color,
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

class _StatTile extends StatelessWidget {
  const _StatTile(
      {required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700)),
            Text(label, style: TextStyle(color: scheme.onSurfaceVariant)),
          ]),
        ]),
      ),
    );
  }
}

class _WordOfDayCard extends StatelessWidget {
  const _WordOfDayCard({required this.future, required this.onOpen});
  final Future<WordEntry?> future;
  final void Function(String) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return FutureBuilder<WordEntry?>(
      future: future,
      builder: (context, snap) {
        final e = snap.data;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: [
                scheme.primary,
                Color.alphaBlend(
                    scheme.tertiary.withValues(alpha: 0.45), scheme.primary),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: e == null ? null : () => onOpen(e.word),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.auto_awesome,
                          size: 18, color: scheme.onPrimary),
                      const SizedBox(width: 8),
                      Text(s.wordOfDay.toUpperCase(),
                          style: text.labelMedium?.copyWith(
                              color: scheme.onPrimary,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w600)),
                      const Spacer(),
                      if (e != null)
                        IconTheme(
                          data: IconThemeData(color: scheme.onPrimary),
                          child: SpeakButton(e.word),
                        ),
                    ]),
                    const SizedBox(height: 4),
                    if (e == null)
                      SizedBox(
                        height: 72,
                        child: Center(
                          child: snap.connectionState == ConnectionState.done
                              ? const SizedBox.shrink()
                              : CircularProgressIndicator(
                                  color: scheme.onPrimary),
                        ),
                      )
                    else ...[
                      Text(e.word,
                          style: text.headlineMedium?.copyWith(
                              color: scheme.onPrimary,
                              fontWeight: FontWeight.w700)),
                      if (e.partsOfSpeech.isNotEmpty)
                        Text(
                            e.partsOfSpeech
                                .map((p) => posLabel(p, s.th))
                                .join(' · '),
                            style: text.bodySmall?.copyWith(
                                color: scheme.onPrimary.withValues(alpha: 0.8))),
                      const SizedBox(height: 8),
                      Text(e.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium
                              ?.copyWith(color: scheme.onPrimary)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
