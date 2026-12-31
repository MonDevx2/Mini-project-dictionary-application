import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/review.dart';
import '../core/strings.dart';
import '../core/theme.dart';

final _nightTheme = buildTheme(Night.ink, Brightness.dark);

/// Shows [child] in the night-sky colours, whatever the app theme is.
class NightTheme extends StatelessWidget {
  const NightTheme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: _nightTheme,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light
              .copyWith(statusBarColor: Colors.transparent),
          child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white), child: child),
        ),
      );
}

/// A full night-sky screen with faint stars behind [child].
class NightScaffold extends StatelessWidget {
  const NightScaffold({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => NightTheme(
        child: Scaffold(
          backgroundColor: Night.sky,
          body: CustomPaint(painter: const StarDust(), child: child),
        ),
      );
}

/// A piece of night sky on a reading screen. In the dark theme, where the
/// screen itself is as dark, an outline sets it apart.
class NightCard extends StatelessWidget {
  const NightCard(
      {super.key,
      required this.child,
      this.dust = const StarDust(count: 0),
      this.onTap});
  final Widget child;
  final StarDust dust;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return NightTheme(
      child: Material(
        color: Night.sky,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: dark ? const BorderSide(color: Night.raised) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(painter: dust, child: child),
        ),
      ),
    );
  }
}

/// Faint background stars, always in the same places.
class StarDust extends CustomPainter {
  const StarDust({this.count = 36, this.seed = 9});
  final int count;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(seed);
    final paint = Paint()..color = Night.line;
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
          Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
          0.8 + rnd.nextDouble() * 0.8,
          paint);
    }
  }

  @override
  bool shouldRepaint(StarDust old) => false;
}

/// How a word looks in the sky: strong words shine, fading ones are hollow.
class StarDot extends StatelessWidget {
  const StarDot(this.memory, {super.key, this.size = 14, this.onNight = true});
  final Memory memory;
  final double size;
  final bool onNight;

  @override
  Widget build(BuildContext context) {
    final fading = memory == Memory.fading;
    final strong = memory == Memory.strong;
    final color = onNight || strong ? Night.star : const Color(0xFFB9BDEB);
    return SizedBox.square(
      dimension: size * 1.9,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: strong
              ? Night.star.withValues(alpha: onNight ? 0.22 : 0.4)
              : null,
        ),
        child: Center(
          child: fading
              ? CustomPaint(
                  size: Size.square(size * 0.9),
                  painter: _HollowStar(
                      onNight ? Night.soft : const Color(0xFF5A5E85)))
              : Container(
                  width: strong ? size : size * 0.8,
                  height: strong ? size : size * 0.8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: strong
                        ? (onNight ? Night.star : const Color(0xFFF2B21B))
                        : (onNight ? Night.dimStar : color),
                  ),
                ),
        ),
      ),
    );
  }
}

class _HollowStar extends CustomPainter {
  const _HollowStar(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    const dashes = 7;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
          rect, i * 2 * pi / dashes, 2 * pi / dashes * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_HollowStar old) => old.color != color;
}

/// One star of a [StarMap]; [at] runs from 0 to 1 across the map.
class MapStar {
  const MapStar(this.word, this.at, this.dot,
      {this.color = Colors.white, this.bold = true});
  final String word;
  final Offset at;
  final Widget dot;
  final Color color;
  final bool bold;
}

class MapLine {
  const MapLine(this.from, this.to, this.color, {this.dashed = false});
  final int from;
  final int to;
  final Color color;
  final bool dashed;
}

/// Named stars joined by lines. Fills the space it is given.
class StarMap extends StatelessWidget {
  const StarMap({
    super.key,
    required this.stars,
    required this.lines,
    this.onTap,
    this.selected,
    this.labelWidth = 112,
    this.fontSize = 14,
  });
  final List<MapStar> stars;
  final List<MapLine> lines;
  final ValueChanged<String>? onTap;
  final String? selected;
  final double labelWidth;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      Offset at(int i) => Offset(
          (stars[i].at.dx * size.width)
              .clamp(labelWidth / 2, size.width - labelWidth / 2),
          stars[i].at.dy * size.height);
      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _LinesPainter([
              for (final l in lines) (at(l.from), at(l.to), l.color, l.dashed)
            ]),
          ),
        ),
        for (final (i, star) in stars.indexed)
          Positioned(
            left: at(i).dx - labelWidth / 2,
            top: at(i).dy - 14,
            width: labelWidth,
            child: _star(star),
          ),
      ]);
    });
  }

  Widget _star(MapStar star) {
    final isSelected = star.word == selected;
    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: isSelected ? Night.star : Night.sky.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        star.word,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: fontSize,
          height: 1.4,
          fontWeight: star.bold ? FontWeight.w700 : FontWeight.w400,
          color: isSelected ? Night.ink : star.color,
        ),
      ),
    );
    final body = Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
          height: 28,
          child: OverflowBox(maxHeight: 60, maxWidth: 60, child: star.dot)),
      label,
    ]);
    if (onTap == null) return body;
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap!(star.word),
        child: body,
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  const _LinesPainter(this.lines);
  final List<(Offset, Offset, Color, bool)> lines;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (a, b, color, dashed) in lines) {
      drawStarLine(canvas, a, b, color, dashed: dashed);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) => true;
}

void drawStarLine(Canvas canvas, Offset a, Offset b, Color color,
    {bool dashed = false, double width = 1.6}) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  if (!dashed) return canvas.drawLine(a, b, paint);
  final length = (b - a).distance;
  final step = (b - a) / length;
  for (var d = 0.0; d < length; d += 9) {
    canvas.drawLine(a + step * d, a + step * min(d + 3, length), paint);
  }
}

/// Days in a row, shown at the top of the home and games screens.
class StreakChip extends StatelessWidget {
  const StreakChip({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.streak == 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 36,
      padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.local_fire_department_rounded,
            size: 20,
            color: dark ? const Color(0xFFFF9B70) : const Color(0xFFC2410C)),
        const SizedBox(width: 6),
        Text(S.of(context).streakDays(app.streak),
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface)),
      ]),
    );
  }
}

/// Close button, lives or a clock on the left, score on the right.
class GameBar extends StatelessWidget {
  const GameBar(
      {super.key, this.lives, this.middle, required this.score, this.action});
  final int? lives;
  final Widget? middle;
  final Widget score;
  final Widget? action;

  static const maxLives = 3;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, 4, action == null ? 20 : 4, 0),
      child: Row(children: [
        IconButton(
          tooltip: S.of(context).exit,
          color: Colors.white,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        if (lives != null)
          Semantics(
            label: '$lives / $maxLives',
            child: Row(children: [
              for (var i = 0; i < maxLives; i++)
                AnimatedScale(
                  scale: i < lives! ? 1 : 0.8,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.elasticOut,
                  child: Icon(
                    i < lives!
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: i < lives! ? Night.coral : Night.line,
                  ),
                ),
            ]),
          ),
        const SizedBox(width: 8),
        Expanded(child: middle ?? const SizedBox.shrink()),
        const SizedBox(width: 12),
        score,
        if (action != null) action!,
      ]),
    );
  }
}

/// White card that explains an answer before the game goes on.
class TeachCard extends StatelessWidget {
  const TeachCard({
    super.key,
    required this.title,
    this.details = const [],
    this.note,
    required this.button,
    required this.onNext,
    this.word,
  });
  final String title;
  final List<String> details;
  final String? note;
  final String button;
  final VoidCallback onNext;

  /// Adds a speaker button for this word.
  final Widget? word;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Transform.translate(
          offset: Offset(0, 60 * v),
          child: Opacity(opacity: 1 - v, child: child)),
      child: Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(28)),
          child: DefaultTextStyle.merge(
            style:
                const TextStyle(color: Night.ink, fontSize: 15, height: 1.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 22,
                            height: 1.35,
                            fontWeight: FontWeight.w800)),
                  ),
                  if (word != null)
                    IconTheme(
                        data: const IconThemeData(color: Color(0xFF2F37A8)),
                        child: word!),
                ]),
                for (final d in details) Text(d),
                if (note != null)
                  Text(note!,
                      style: const TextStyle(
                          fontSize: 14, color: Color(0xFF5A5E85))),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Night.ink,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  onPressed: onNext,
                  child: Text(button),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
