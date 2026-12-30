import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/strings.dart';
import '../games/games_hub_page.dart';
import 'search_page.dart';
import 'settings_page.dart';
import 'word_list_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final pages = [
      SearchPage(onOpenPractice: () => _go(3)),
      const WordListPage(kind: WordListKind.saved),
      const WordListPage(kind: WordListKind.history),
      const GamesHubPage(),
      const SettingsPage(),
    ];
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (final (i, p) in pages.indexed)
              AnimatedOpacity(
                opacity: i == _index ? 1 : 0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                child: AnimatedSlide(
                  offset: i == _index ? Offset.zero : const Offset(0, 0.02),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  child: p,
                ),
              ),
          ],
        ),
        bottomNavigationBar: FloatingNavBar(
          index: _index,
          onSelect: _go,
          items: [
            NavItem(Icons.search_rounded, Icons.search_rounded, s.navSearch),
            NavItem(Icons.star_outline_rounded, Icons.star_rounded, s.navSaved),
            NavItem(Icons.history_rounded, Icons.history_rounded, s.navHistory),
            NavItem(Icons.sports_esports_outlined, Icons.sports_esports_rounded,
                s.navQuiz),
            NavItem(
                Icons.settings_outlined, Icons.settings_rounded, s.navSettings),
          ],
        ),
      ),
    );
  }
}

class NavItem {
  const NavItem(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Floating pill-shaped navigation bar. The selected tab grows to show its
/// label on a tinted capsule; the others show only their icon.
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Container(
          height: 66,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: dark ? scheme.surfaceContainerHigh : scheme.surface,
            borderRadius: BorderRadius.circular(33),
            border: Border.all(
                color:
                    scheme.outlineVariant.withValues(alpha: dark ? 0.4 : 0.6)),
            boxShadow: [
              BoxShadow(
                color: (dark ? Colors.black : scheme.primary)
                    .withValues(alpha: dark ? 0.35 : 0.12),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: LayoutBuilder(builder: (context, box) {
            // Selected tab gets 2.5x the width of the others.
            const big = 2.5;
            final unit = box.maxWidth / (items.length - 1 + big);
            return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, item) in items.indexed)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                      width: unit * (i == index ? big : 1),
                      child: _NavButton(
                        item: item,
                        selected: i == index,
                        onTap: () {
                          if (i != index) HapticFeedback.selectionClick();
                          onSelect(i);
                        },
                      ),
                    ),
                ]);
          }),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton(
      {required this.item, required this.selected, required this.onTap});
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const duration = Duration(milliseconds: 380);
    const curve = Curves.easeOutCubic;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: Tooltip(
        message: selected ? '' : item.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: duration,
            curve: curve,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: selected
                  ? LinearGradient(colors: [
                      scheme.primary,
                      Color.alphaBlend(scheme.tertiary.withValues(alpha: 0.5),
                          scheme.primary),
                    ])
                  : null,
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      )
                    ]
                  : null,
            ),
            child: ClipRect(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: selected ? 1 : 0),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.elasticOut,
                    builder: (context, v, _) => Transform.scale(
                      scale: 1 + 0.12 * v,
                      child: Icon(
                        selected ? item.selectedIcon : item.icon,
                        size: 24,
                        color: Color.lerp(scheme.onSurfaceVariant,
                            scheme.onPrimary, v.clamp(0.0, 1.0)),
                      ),
                    ),
                  ),
                  Flexible(
                    child: AnimatedSize(
                      duration: duration,
                      curve: curve,
                      child: selected
                          ? Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.fade,
                                softWrap: false,
                                style: TextStyle(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
