import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../screens/quiz_page.dart';
import 'game_fx.dart';
import 'spell_game.dart';
import 'word_rain_game.dart';

/// Opens [page] with a scale + fade transition.
Future<void> openGame(BuildContext context, Widget page) {
  return Navigator.of(context).push(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 450),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, a1, a2) => page,
    transitionsBuilder: (context, a, a2, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: c,
        child: ScaleTransition(
            scale: Tween(begin: 0.92, end: 1.0).animate(c), child: child),
      );
    },
  ));
}

class GamesHubPage extends StatelessWidget {
  const GamesHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final games = [
      _GameInfo(
        title: s.rainTitle,
        desc: s.rainDesc,
        icon: Icons.bubble_chart_rounded,
        colors: const [Color(0xFF3D2DB5), Color(0xFF0F8FCF)],
        best: app.bestScore(WordRainGame.id),
        open: () => openGame(context, const WordRainGame()),
      ),
      _GameInfo(
        title: s.spellTitle,
        desc: s.spellDesc,
        icon: Icons.abc_rounded,
        colors: const [Color(0xFFFF7A59), Color(0xFFE63E8C)],
        best: app.bestScore(SpellGame.id),
        open: () => openGame(context, const SpellGame()),
      ),
      _GameInfo(
        title: s.quizTitle,
        desc: s.quizDesc,
        icon: Icons.quiz_rounded,
        colors: const [Color(0xFF00A88E), Color(0xFF3BB273)],
        best: app.bestScore('quiz'),
        open: () => openGame(context, const QuizPage()),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            FadeSlideIn(
              child: Text(s.gamesTitle,
                  style: text.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
            FadeSlideIn(
              delay: const Duration(milliseconds: 60),
              child: Text(s.gamesSub,
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ),
            const SizedBox(height: 20),
            FadeSlideIn(
              delay: const Duration(milliseconds: 120),
              child: const ProgressCard(),
            ),
            const SizedBox(height: 20),
            for (final (i, g) in games.indexed)
              FadeSlideIn(
                delay: Duration(milliseconds: 200 + i * 90),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _GameCard(info: g),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Level, XP bar and day streak.
class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final toNext = AppState.xpPerLevel - app.xp % AppState.xpPerLevel;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient:
                  LinearGradient(colors: [scheme.primary, scheme.tertiary]),
            ),
            alignment: Alignment.center,
            child: Text('${app.level}',
                style: text.titleLarge?.copyWith(
                    color: scheme.onPrimary, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(s.levelLabel(app.level),
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Icon(Icons.local_fire_department_rounded,
                      size: 20,
                      color:
                          app.streak > 0 ? Colors.deepOrange : scheme.outline),
                  const SizedBox(width: 2),
                  Text('${app.streak}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: app.levelProgress),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) =>
                        LinearProgressIndicator(value: v, minHeight: 10),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  app.streak > 0
                      ? '${s.xpToNext(toNext)} · ${s.streakDays(app.streak)}'
                      : s.xpToNext(toNext),
                  style:
                      text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _GameInfo {
  const _GameInfo({
    required this.title,
    required this.desc,
    required this.icon,
    required this.colors,
    required this.best,
    required this.open,
  });
  final String title;
  final String desc;
  final IconData icon;
  final List<Color> colors;
  final int best;
  final VoidCallback open;
}

class _GameCard extends StatefulWidget {
  const _GameCard({required this.info});
  final _GameInfo info;

  @override
  State<_GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<_GameCard>
    with SingleTickerProviderStateMixin {
  late final _float =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final g = widget.info;
    return Pressable(
      onTap: g.open,
      child: Container(
        height: 168,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            colors: g.colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: g.colors.last.withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(children: [
          Positioned(
            right: -10,
            top: 0,
            bottom: 0,
            child: AnimatedBuilder(
              animation: _float,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, (_float.value - 0.5) * 14),
                child: Transform.rotate(
                    angle: (_float.value - 0.5) * 0.15, child: child),
              ),
              child: Icon(g.icon,
                  size: 130, color: Colors.white.withValues(alpha: 0.22)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                SizedBox(
                  width: 230,
                  child: Text(g.desc,
                      maxLines: 2,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85))),
                ),
                const Spacer(),
                Row(children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.play_arrow_rounded,
                          size: 18, color: g.colors.first),
                      const SizedBox(width: 4),
                      Text(s.play,
                          style: TextStyle(
                              color: g.colors.first,
                              fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.emoji_events_rounded,
                      size: 18, color: Colors.white70),
                  const SizedBox(width: 4),
                  Text(s.bestLabel(g.best),
                      style: const TextStyle(color: Colors.white70)),
                ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
