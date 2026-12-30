import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../games/game_fx.dart';
import '../widgets/common.dart';

enum WordListKind { saved, history }

/// Shared screen for saved words and search history.
class WordListPage extends StatefulWidget {
  const WordListPage({super.key, required this.kind});
  final WordListKind kind;

  @override
  State<WordListPage> createState() => _WordListPageState();
}

class _WordListPageState extends State<WordListPage> {
  String _filter = '';
  bool _alphabetical = false;

  bool get _saved => widget.kind == WordListKind.saved;

  Future<void> _confirmClear(S s, AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_outlined),
        title: Text(_saved ? s.clearSavedQ : s.clearHistoryQ),
        content: Text(s.cannotUndo),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s.delete)),
        ],
      ),
    );
    if (ok != true) return;
    _saved ? app.clearFavorites() : app.clearHistory();
    if (mounted) showToast(context, s.allCleared);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final all = _saved ? app.favorites : app.history;
    var items = all
        .where((w) => w.toLowerCase().contains(_filter.toLowerCase()))
        .toList();
    if (_alphabetical) {
      items.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_saved ? s.savedTitle : s.historyTitle),
        actions: [
          if (all.isNotEmpty) ...[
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
              onPressed: () => _confirmClear(s, app),
            ),
          ],
        ],
      ),
      body: all.isEmpty
          ? EmptyState(
              icon: _saved ? Icons.star_outline_rounded : Icons.history_rounded,
              title: _saved ? s.savedEmpty : s.historyEmpty,
              subtitle: _saved ? s.savedEmptyHint : s.historyEmptyHint,
            )
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _filter = v.trim()),
                  decoration: InputDecoration(
                    hintText: s.filter,
                    prefixIcon: const Icon(Icons.filter_list_rounded),
                    isDense: true,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(s.itemCount(items.length),
                      style: TextStyle(color: scheme.onSurfaceVariant)),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final w = items[i];
                    return FadeSlideIn(
                        key: ValueKey('fade-${widget.kind}-$w'),
                        delay: Duration(milliseconds: i < 12 ? i * 35 : 0),
                        offset: const Offset(24, 0),
                        child: Dismissible(
                          key: ValueKey('${widget.kind}-$w'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(Icons.delete_outline,
                                color: scheme.onErrorContainer),
                          ),
                          onDismissed: (_) {
                            final pos = all.indexOf(w);
                            _saved
                                ? app.removeFavorite(w)
                                : app.removeHistory(w);
                            showToast(context, s.deleted(w),
                                actionLabel: s.undo,
                                onAction: () => _saved
                                    ? app.restoreFavorite(w, pos)
                                    : app.restoreHistory(w, pos));
                          },
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: scheme.secondaryContainer,
                              foregroundColor: scheme.onSecondaryContainer,
                              child: Text(
                                isThaiText(w) ? 'TH' : 'EN',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                            title: Text(w,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SpeakButton(w, tooltip: s.listen),
                                if (!_saved)
                                  IconButton(
                                    tooltip:
                                        app.isFavorite(w) ? s.saved : s.save,
                                    icon: Icon(app.isFavorite(w)
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded),
                                    color: app.isFavorite(w)
                                        ? scheme.primary
                                        : null,
                                    onPressed: () => app.toggleFavorite(w),
                                  ),
                              ],
                            ),
                            onTap: () => openWord(context, w),
                          ),
                        ));
                  },
                ),
              ),
            ]),
    );
  }
}
