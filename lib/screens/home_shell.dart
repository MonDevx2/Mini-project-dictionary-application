import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/outside.dart';
import '../core/reminders.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../games/game_art.dart';
import '../games/games_hub_page.dart';
import '../widgets/night.dart';
import 'look_up_page.dart';
import 'my_words_page.dart';
import 'review_page.dart';
import 'scan_page.dart';
import 'search_page.dart';
import 'settings_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// The tabs that were opened. The others are not built yet, so that the app
  /// starts sooner.
  final _opened = {0};

  /// Made once, so that a change of the state only builds the open tab.
  late final _pages = [
    SearchPage(onOpenWords: () => _go(1), onOpenGames: () => _go(2)),
    MyWordsPage(onFindWord: () => _go(0), onOpenGames: () => _go(2)),
    const GamesHubPage(),
    const SettingsPage(),
  ];

  /// The page with the last text from another app.
  Route<void>? _lookUp;

  @override
  void initState() {
    super.initState();
    Reminders.instance.tapped.addListener(_onReminder);
    Outside.instance.listen(_onVisit);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onReminder();
      _onVisit();
      if (mounted) resumeScan(context);
    });
  }

  @override
  void dispose() {
    Reminders.instance.tapped.removeListener(_onReminder);
    Outside.instance.listen(null);
    super.dispose();
  }

  /// A tapped reminder leads straight to the review.
  Future<void> _onReminder() async {
    if (!mounted || !Reminders.instance.tapped.value) return;
    Reminders.instance.tapped.value = false;
    await _review();
  }

  Future<void> _review() async {
    if (ReviewPage.isOpen) return;
    if (await openReview(context) && mounted) _go(2);
  }

  /// Someone came in with a text from another app, or from the widget.
  Future<void> _onVisit() async {
    final visit = await Outside.instance.take();
    if (visit == null || !mounted) return;
    if (visit.text.isEmpty) return _review();
    final page = await pageFor(visit.text);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    // The text before it goes, with all that was opened from there.
    if (_lookUp case final old? when old.isActive) {
      navigator
        ..popUntil((r) => r == old)
        ..pop();
    }
    final route = _lookUp = MaterialPageRoute<void>(builder: (_) => page);
    await navigator.push(route);
    if (_lookUp != route) return;
    _lookUp = null;
    if (visit.leave) await Outside.instance.leave();
  }

  void _go(int i) => setState(() {
        _index = i;
        _opened.add(i);
      });

  /// The night-sky tabs: my words and games.
  bool get _night => _index == 1 || _index == 2;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final bar = FloatingNavBar(
      index: _index,
      onSelect: _go,
      items: [
        NavItem(Icons.search_rounded, s.navSearch),
        NavItem(Icons.auto_awesome_rounded, s.navWords),
        NavItem(Icons.sports_esports_rounded, s.navGames),
        NavItem(Icons.person_rounded, s.navMe),
      ],
    );
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (final (i, p) in _pages.indexed)
              AnimatedOpacity(
                opacity: i == _index ? 1 : 0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                child: AnimatedSlide(
                  offset: i == _index ? Offset.zero : const Offset(0, 0.02),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  // The games tab moves all the time; rest it when hidden.
                  child: TickerMode(
                    enabled: i == _index,
                    child: _opened.contains(i)
                        ? AppScope(state: app, child: p)
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
          ],
        ),
        backgroundColor: _index == 2
            ? GameLook.hub.bottom
            : _night
                ? Night.sky
                : null,
        bottomNavigationBar: _night ? NightTheme(child: bar) : bar,
      ),
    );
  }
}

class NavItem {
  const NavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

/// Floating pill-shaped navigation bar.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.index,
    required this.onSelect,
    required this.items,
  });
  final int index;
  final ValueChanged<int> onSelect;
  final List<NavItem> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Container(
          height: 64,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(32),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x2412143A),
                  blurRadius: 24,
                  offset: Offset(0, 8)),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, item) in items.indexed)
                Expanded(child: _button(scheme, item, i)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(ColorScheme scheme, NavItem item, int i) {
    final selected = i == index;
    final color = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!selected) HapticFeedback.selectionClick();
          onSelect(i);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color:
                selected ? scheme.primary : scheme.primary.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, size: 22, color: color),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.label,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
