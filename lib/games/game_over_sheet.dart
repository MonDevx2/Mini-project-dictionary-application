import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../widgets/common.dart';
import 'game_fx.dart';

/// Animated end-of-game card shared by the arcade games.
class GameOverCard extends StatelessWidget {
  const GameOverCard({
    super.key,
    required this.title,
    required this.score,
    required this.best,
    required this.isBest,
    required this.xp,
    required this.review,
    required this.onReplay,
    required this.onExit,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final int score;
  final int best;
  final bool isBest;
  final int xp;
  final List<(String, String)> review;
  final VoidCallback onReplay;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.elasticOut,
      builder: (context, v, child) =>
          Transform.scale(scale: 0.6 + 0.4 * v, child: child),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 620),
          child: Card(
            elevation: 12,
            color: scheme.surface,
            margin: const EdgeInsets.all(24),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                Icon(isBest ? Icons.emoji_events_rounded : Icons.flag_rounded,
                    size: 56, color: isBest ? Colors.amber : scheme.primary),
                const SizedBox(height: 8),
                Text(title,
                    textAlign: TextAlign.center,
                    style: text.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                if (subtitle != null)
                  Text(subtitle!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 16),
                Center(
                  child: AnimatedCount(score,
                      style: text.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800, color: scheme.primary)),
                ),
                Text(s.score,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (isBest)
                      Chip(
                        avatar: const Icon(Icons.star_rounded,
                            color: Colors.amber, size: 18),
                        label: Text(s.newBest),
                      )
                    else
                      Chip(label: Text(s.bestLabel(best))),
                    Chip(
                      avatar: Icon(Icons.bolt_rounded,
                          color: scheme.tertiary, size: 18),
                      label: Text(s.xpEarned(xp)),
                    ),
                  ],
                ),
                if (review.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(s.wordsToReview,
                      style: text.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  for (final (w, m) in review.take(6))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(w,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(m),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openWord(context, w),
                    ),
                ],
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50)),
                      onPressed: onExit,
                      child: Text(s.exit),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50)),
                      onPressed: onReplay,
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(s.playAgain),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Big animated "3, 2, 1, Go!" countdown. Calls [onDone] at the end.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3200))
    ..forward().whenComplete(() => widget.onDone());

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value * 4;
          final step = v.floor().clamp(0, 3);
          final local = v - step;
          final label = step < 3 ? '${3 - step}' : s.go;
          final scale =
              0.5 + Curves.elasticOut.transform(local.clamp(0, 1)) * 0.7;
          return Center(
            child: Opacity(
              opacity: (1 - local * 0.7).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: scale,
                child: Text(label,
                    style: const TextStyle(
                      fontFamily: 'LINESeedSansTH',
                      fontSize: 96,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      shadows: [Shadow(blurRadius: 24, color: Colors.black38)],
                    )),
              ),
            ),
          );
        },
      ),
    );
  }
}
