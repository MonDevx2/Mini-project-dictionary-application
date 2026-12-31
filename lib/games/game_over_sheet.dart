import 'package:flutter/material.dart';

import '../core/review.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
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
    return ColoredBox(
      color: Night.sky.withValues(alpha: 0.86),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (context, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(
                offset: Offset(0, 40 * (1 - v)), child: child)),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                margin: const EdgeInsets.all(20),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  children: [
                    Text(title,
                        textAlign: TextAlign.center,
                        style: text.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    if (subtitle != null)
                      Text(subtitle!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Center(
                      child: AnimatedCount(score,
                          style: text.displayLarge?.copyWith(
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: Night.star)),
                    ),
                    Text(
                        [
                          isBest ? s.newBest : s.bestLabel(best),
                          s.xpEarned(xp),
                        ].join(' · '),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 20),
                    Text(review.isEmpty ? s.noMistakes : s.wordsToReview,
                        textAlign:
                            review.isEmpty ? TextAlign.center : TextAlign.start,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    for (final (w, m) in review)
                      InkWell(
                        onTap: () => openWord(context, w),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(children: [
                            const StarDot(Memory.learning, size: 10),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text.rich(TextSpan(
                                  text: '$w  ',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700),
                                  children: [
                                    TextSpan(
                                        text: m,
                                        style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w400,
                                            color: scheme.onSurfaceVariant)),
                                  ])),
                            ),
                            Icon(Icons.chevron_right_rounded,
                                color: scheme.onSurfaceVariant),
                          ]),
                        ),
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(54)),
                      onPressed: onReplay,
                      child: Text(s.playAgain),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48)),
                      onPressed: onExit,
                      child: Text(s.exit),
                    ),
                  ],
                ),
              ),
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
