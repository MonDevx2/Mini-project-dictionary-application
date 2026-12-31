import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import 'game_art.dart';
import 'game_fx.dart';

/// Style of the main buttons in the games: a thick key that sinks when
/// pressed.
ButtonStyle gameButton(
    {Color color = Night.star, Color ink = Night.ink, double height = 54}) {
  const depth = 5.0;
  final shine = color.computeLuminance() > 0.4 ? 0.35 : 0.12;
  final radius = BorderRadius.circular(height / 2);
  return FilledButton.styleFrom(
    minimumSize: Size.fromHeight(height + depth),
    padding: const EdgeInsets.fromLTRB(24, 0, 24, depth),
    foregroundColor: ink,
    backgroundColor: Colors.transparent,
    disabledForegroundColor: Night.outline,
    disabledBackgroundColor: Colors.transparent,
    overlayColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: radius),
  ).copyWith(
    backgroundBuilder: (context, states, child) {
      final off = states.contains(WidgetState.disabled);
      final down = states.contains(WidgetState.pressed);
      final face = off ? const Color(0xFF2B2F72) : color;
      return Stack(fit: StackFit.passthrough, children: [
        Positioned.fill(
          top: depth,
          child: DecoratedBox(
            decoration:
                BoxDecoration(color: sideOf(face), borderRadius: radius),
          ),
        ),
        Positioned.fill(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 70),
            padding: EdgeInsets.only(
                top: down ? depth - 1 : 0, bottom: down ? 1 : depth),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(face, Colors.white, off ? 0 : shine)!,
                    face,
                  ],
                ),
              ),
            ),
          ),
        ),
        if (child != null) child,
      ]);
    },
  );
}

/// A raised block, such as a letter or an answer. It lies flat when [depth]
/// is 0.
BoxDecoration raised(Color color, {double radius = 14, double depth = 5}) =>
    BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(color, Colors.white, 0.6)!, color],
      ),
      boxShadow: [
        BoxShadow(color: sideOf(color), offset: Offset(0, depth)),
        BoxShadow(
            color: const Color(0x55060824),
            offset: Offset(0, depth + 5),
            blurRadius: 12),
      ],
    );

/// A pane of dark glass over the sky.
BoxDecoration glass({Color edge = Colors.white, double radius = 28}) =>
    BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xD9262A6E), Color(0xD9181B4E)],
      ),
      border: Border.all(color: edge.withValues(alpha: 0.28), width: 1.2),
    );

/// A small glass label with an optional icon.
class GlassPill extends StatelessWidget {
  const GlassPill(
      {super.key,
      this.icon,
      required this.child,
      this.color = Colors.white,
      this.height = 36});
  final IconData? icon;
  final Widget child;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minHeight: height),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0x8C0B0D2C),
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
            ],
            Flexible(child: child),
          ]),
        ),
      );
}

/// Progress or time left, as a light that runs along a groove.
class GameProgress extends StatelessWidget {
  const GameProgress(this.value,
      {super.key, this.color = Night.star, this.smooth = true});
  final double value;
  final Color color;

  /// Glides to a new value. Off for a clock, which moves by itself.
  final bool smooth;

  @override
  Widget build(BuildContext context) => Semantics(
        value: '${(value * 100).round()}%',
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0.0, 1.0)),
          duration: Duration(milliseconds: smooth ? 500 : 0),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => CustomPaint(
              size: const Size(double.infinity, 18),
              painter: _ProgressPainter(v, color)),
        ),
      );
}

class _ProgressPainter extends CustomPainter {
  const _ProgressPainter(this.value, this.color);
  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 5.0;
    final y = size.height / 2;
    final track =
        RRect.fromLTRBR(0, y - r, size.width, y + r, const Radius.circular(r));
    canvas.drawRRect(track, Paint()..color = const Color(0x8C0B0D2C));
    canvas.drawRRect(
        track,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke);
    final x = r + value * (size.width - 2 * r - 4);
    if (value > 0) {
      canvas.drawRRect(
          RRect.fromLTRBR(0, y - r, x + r, y + r, const Radius.circular(r)),
          Paint()
            ..shader = LinearGradient(colors: [
              Color.lerp(color, Night.raised, 0.35)!,
              color,
            ]).createShader(Rect.fromLTRB(0, 0, x + r, size.height)));
    }
    drawGlow(canvas, Offset(x, y), 15, color.withValues(alpha: 0.55));
    canvas.drawPath(sparklePath(Offset(x, y), 11, 0.3),
        Paint()..color = Color.lerp(color, Colors.white, 0.65)!);
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      old.value != value || old.color != color;
}

/// The score with a star. It jumps up and counts when points come in.
class ScorePill extends StatelessWidget {
  const ScorePill(this.score, {super.key});
  final int score;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: score.toDouble()),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Transform.scale(
          scale: 1 + ((score - v) * 0.02).clamp(0.0, 0.14),
          child: Container(
            height: 38,
            padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
            decoration: BoxDecoration(
              color: const Color(0x8C0B0D2C),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: Night.star.withValues(alpha: 0.45)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const _StarIcon(24),
              const SizedBox(width: 5),
              Text('${v.round()}',
                  style: const TextStyle(
                      fontSize: 19, height: 1.25, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );
}

class _StarIcon extends StatelessWidget {
  const _StarIcon(this.size);
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _StarIconPainter());
}

class _StarIconPainter extends CustomPainter {
  const _StarIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawPath(
        starPath(c, size.width * 0.46), Paint()..color = Night.star);
  }

  @override
  bool shouldRepaint(_StarIconPainter old) => false;
}

/// Close button, lives or a clock on the left, score on the right.
class GameBar extends StatelessWidget {
  const GameBar(
      {super.key,
      this.lives,
      this.middle,
      this.score,
      this.action,
      this.onClose});
  final int? lives;
  final Widget? middle;
  final int? score;
  final Widget? action;

  /// Leaves the game unless given.
  final VoidCallback? onClose;

  static const maxLives = 3;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(children: [
        RoundButton(
          icon: Icons.close_rounded,
          tooltip: S.of(context).exit,
          onPressed: onClose ?? () => Navigator.pop(context),
        ),
        if (lives != null) ...[
          const SizedBox(width: 6),
          Semantics(
            label: '$lives / $maxLives',
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0x8C0B0D2C),
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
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
                      size: 21,
                      color: i < lives! ? Night.coral : Night.line,
                      shadows: [
                        if (i < lives!)
                          const Shadow(color: Color(0x99FF8A75), blurRadius: 9),
                      ],
                    ),
                  ),
              ]),
            ),
          ),
        ],
        const SizedBox(width: 10),
        Expanded(child: middle ?? const SizedBox.shrink()),
        const SizedBox(width: 10),
        if (score != null) ScorePill(score!),
        if (action != null) ...[const SizedBox(width: 6), action!],
      ]),
    );
  }
}

/// A round glass button in the bar of a game.
class RoundButton extends StatelessWidget {
  const RoundButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: Night.line,
          backgroundColor: const Color(0x8C0B0D2C),
          disabledBackgroundColor: const Color(0x590B0D2C),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
          fixedSize: const Size.square(40),
          minimumSize: const Size.square(40),
          padding: EdgeInsets.zero,
        ),
        icon: Icon(icon, size: 22),
        onPressed: onPressed,
      );
}

/// White card that explains an answer before the game goes on. The badge is
/// gold after a right answer and coral after a mistake.
class TeachCard extends StatelessWidget {
  const TeachCard({
    super.key,
    required this.title,
    this.details = const [],
    this.note,
    required this.button,
    required this.onNext,
    this.word,
    this.right = false,
    this.other,
    this.onOther,
  });
  final String title;
  final List<String> details;
  final String? note;
  final String button;
  final VoidCallback onNext;
  final bool right;

  /// Adds a second button.
  final String? other;
  final VoidCallback? onOther;

  /// Adds a speaker button for this word.
  final Widget? word;

  @override
  Widget build(BuildContext context) {
    final color = right ? Night.star : Night.coral;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Transform.translate(
          offset: Offset(0, 90 * v),
          child: Opacity(opacity: (1 - v).clamp(0.0, 1.0), child: child)),
      child: Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(Colors.white, color, 0.22)!,
                Colors.white,
              ],
              stops: const [0, 0.55],
            ),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x80060824),
                  blurRadius: 28,
                  offset: Offset(0, 10)),
            ],
          ),
          child: DefaultTextStyle.merge(
            style:
                const TextStyle(color: Night.ink, fontSize: 15, height: 1.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: raised(color, radius: 20, depth: 3),
                    child: Icon(
                        right
                            ? Icons.auto_awesome_rounded
                            : Icons.lightbulb_rounded,
                        size: 22,
                        color: Night.ink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 21,
                            height: 1.35,
                            fontWeight: FontWeight.w800)),
                  ),
                  if (word != null)
                    IconTheme(
                        data: const IconThemeData(color: Color(0xFF2F37A8)),
                        child: word!),
                ]),
                const SizedBox(height: 8),
                for (final d in details) Text(d),
                if (note != null)
                  Text(note!,
                      style: const TextStyle(
                          fontSize: 14, color: Color(0xFF5A5E85))),
                const SizedBox(height: 14),
                FilledButton(
                  style: gameButton(
                      color: const Color(0xFF353B9E),
                      ink: Colors.white,
                      height: 48),
                  onPressed: onNext,
                  child: Text(button),
                ),
                if (other != null)
                  TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF353B9E),
                        minimumSize: const Size.fromHeight(48)),
                    onPressed: onOther,
                    child: Text(other!),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum OptionState { idle, correct, wrong, dimmed }

/// An answer to pick, with its [letter] in front.
class OptionTile extends StatelessWidget {
  const OptionTile(
      {super.key,
      required this.letter,
      required this.label,
      required this.state,
      required this.onTap});
  final String letter;
  final String label;
  final OptionState state;

  /// Called with the middle of the tile on the screen.
  final ValueChanged<Offset> onTap;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData? icon) = switch (state) {
      OptionState.idle || OptionState.dimmed => (const Color(0xFFE9E1FA), null),
      OptionState.correct => (Night.star, Icons.check_rounded),
      OptionState.wrong => (const Color(0xFFFF9C89), Icons.close_rounded),
    };
    final idle = state == OptionState.idle;
    return Semantics(
      button: true,
      child: Pressable(
        onTap: !idle
            ? null
            : () {
                final box = context.findRenderObject()! as RenderBox;
                onTap(box.localToGlobal(box.size.center(Offset.zero)));
              },
        child: AnimatedOpacity(
          opacity: state == OptionState.dimmed ? 0.4 : 1,
          duration: const Duration(milliseconds: 250),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
            decoration: raised(color, radius: 20),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Color(0xFF353B9E)),
                child: icon != null
                    ? Icon(icon, size: 24, color: Colors.white)
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(letter,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 18,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: Night.ink)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
