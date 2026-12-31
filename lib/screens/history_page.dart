import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../data/models.dart';
import '../widgets/common.dart';

/// Words the user has looked up, newest first.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _filter = '';

  Future<void> _clear() async {
    final s = S.of(context);
    if (!await confirmDelete(context, s.clearHistoryQ) || !mounted) return;
    AppScope.read(context).clearHistory();
    showToast(context, s.allCleared);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final all = app.history;
    final items = all
        .where((w) => w.toLowerCase().contains(_filter.toLowerCase()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(s.historyTitle),
        actions: [
          if (all.isNotEmpty)
            IconButton(
              tooltip: s.clearAll,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _clear,
            ),
        ],
      ),
      body: all.isEmpty
          ? EmptyState(
              icon: Icons.history_rounded,
              title: s.historyEmpty,
              subtitle: s.historyEmptyHint,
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
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final w = items[i];
                    final kept = app.isFavorite(w);
                    return SwipeToDelete(
                      key: ValueKey('history-$w'),
                      onDelete: () {
                        final pos = all.indexOf(w);
                        app.removeHistory(w);
                        showToast(context, s.deleted(w),
                            actionLabel: s.undo,
                            onAction: () => app.restoreHistory(w, pos));
                      },
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: scheme.secondaryContainer,
                          foregroundColor: scheme.onSecondaryContainer,
                          child: Text(isThaiText(w) ? 'TH' : 'EN',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                        title: Text(w,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        trailing:
                            Row(mainAxisSize: MainAxisSize.min, children: [
                          SpeakButton(w, tooltip: s.listen),
                          IconButton(
                            tooltip: kept ? s.kept : s.keep,
                            isSelected: kept,
                            icon: const Icon(Icons.star_outline_rounded),
                            selectedIcon: const Icon(Icons.star_rounded,
                                color: Color(0xFFF2B21B)),
                            onPressed: () => app.toggleFavorite(w),
                          ),
                        ]),
                        onTap: () => openWord(context, w),
                      ),
                    );
                  },
                ),
              ),
            ]),
    );
  }
}
