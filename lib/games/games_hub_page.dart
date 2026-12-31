import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../screens/quiz_page.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
import 'constellation_game.dart';
import 'game_fx.dart';
import 'listen_game.dart';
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

    final games = [
      _Game(s.starTitle, s.starDesc, s.skillSynonyms, _Art.stars,
          ConstellationGame.id, const ConstellationGame(),
          isNew: true),
      _Game(s.rainTitle, s.rainDesc, s.skillMeaning, _Art.rain, WordRainGame.id,
          const WordRainGame()),
      _Game(s.listenTitle, s.listenDesc, s.skillListening, _Art.sound,
          ListenGame.id, const ListenGame(),
          isNew: true),
      _Game(s.spellTitle, s.spellDesc, s.skillSpelling, _Art.letters,
          SpellGame.id, const SpellGame()),
      _Game(s.quizTitle, s.quizDesc, s.skillMeaning, _Art.choices, QuizPage.id,
          const QuizPage()),
    ];

    return NightScaffold(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            Row(children: [
              Expanded(
                child: ScreenTitle(s.gamesTitle),
              ),
              const StreakChip(),
            ]),
            const SizedBox(height: 16),
            const DailyGoalCard(),
            const SizedBox(height: 20),
            _LevelPicker(
                level: app.gameLevel, onPick: (l) => app.gameLevel = l),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Text(s.levelHint(app.gameLevel),
                  style: const TextStyle(fontSize: 14, color: Night.soft)),
            ),
            for (final (i, g) in games.indexed)
              FadeSlideIn(
                delay: Duration(milliseconds: 60 * i),
                child: _GameRow(g, best: app.bestScore(g.id)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Today's goal as a line of stars, one for each word answered correctly.
class DailyGoalCard extends StatelessWidget {
  const DailyGoalCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final done = AppScope.of(context).todayCount;
    const goal = AppState.dailyGoal;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
          color: Night.star, borderRadius: BorderRadius.circular(28)),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Night.ink),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.goalTitle(goal),
              style: const TextStyle(
                  fontSize: 21, height: 1.4, fontWeight: FontWeight.w800)),
          Text(s.goalProgress(done, goal),
              style: const TextStyle(fontSize: 14, height: 1.4)),
          const SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            tween: Tween(end: min(done, goal).toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CustomPaint(
                size: const Size(double.infinity, 20),
                painter: _GoalPainter(v, goal)),
          ),
        ]),
      ),
    );
  }
}

class _GoalPainter extends CustomPainter {
  const _GoalPainter(this.done, this.goal);
  final double done;
  final int goal;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 7.0;
    final y = size.height / 2;
    double x(num i) => r + 1 + i * (size.width - 2 * r - 2) / (goal - 1);
    drawStarLine(canvas, Offset(x(0), y), Offset(x(goal - 1), y), Night.ink,
        dashed: true);
    if (done > 1) {
      drawStarLine(canvas, Offset(x(0), y), Offset(x(done - 1), y), Night.ink,
          width: 2.5);
    }
    final fill = Paint()..color = Night.star;
    final ink = Paint()..color = Night.ink;
    final ring = Paint()
      ..color = Night.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < goal; i++) {
      final c = Offset(x(i), y);
      canvas.drawCircle(c, r, i < done.round() ? ink : fill);
      canvas.drawCircle(c, r, ring);
    }
  }

  @override
  bool shouldRepaint(_GoalPainter old) => old.done != done;
}

class _LevelPicker extends StatelessWidget {
  const _LevelPicker({required this.level, required this.onPick});
  final int level;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => PillTabs(
        labels: [
          for (final l in const [1, 2, 3]) S.of(context).levelName(l)
        ],
        index: level - 1,
        onSelect: (i) => onPick(i + 1),
      );
}

/// A pill with a few choices, the chosen one white.
class PillTabs extends StatelessWidget {
  const PillTabs(
      {super.key,
      required this.labels,
      required this.index,
      required this.onSelect});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          color: Night.panel, borderRadius: BorderRadius.circular(26)),
      child: Row(children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == index,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 44,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: i == index
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: FittedBox(
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: i == index ? Night.ink : Night.soft)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Game {
  const _Game(this.title, this.desc, this.skill, this.art, this.id, this.page,
      {this.isNew = false});
  final String title;
  final String desc;
  final String skill;
  final _Art art;
  final String id;
  final Widget page;
  final bool isNew;
}

class _GameRow extends StatelessWidget {
  const _GameRow(this.game, {required this.best});
  final _Game game;
  final int best;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Pressable(
      onTap: () => openGame(context, game.page),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          color: Colors.transparent,
          border: Border(bottom: BorderSide(color: Night.raised)),
        ),
        child: Row(children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
                color: Night.raised, borderRadius: BorderRadius.circular(20)),
            child: CustomPaint(painter: _ArtPainter(game.art)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(game.title,
                      style: const TextStyle(
                          fontSize: 18,
                          height: 1.4,
                          fontWeight: FontWeight.w800)),
                ),
                if (game.isNew && best == 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(
                        color: Night.star,
                        borderRadius: BorderRadius.circular(10)),
                    child: Text(s.isNew,
                        style: const TextStyle(
                            fontSize: 12,
                            height: 1.7,
                            fontWeight: FontWeight.w700,
                            color: Night.ink)),
                  ),
                ],
              ]),
              Text(game.desc,
                  style: const TextStyle(
                      fontSize: 14, height: 1.4, color: Night.soft)),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(game.skill,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Night.star)),
            if (best > 0)
              Text(s.bestLabel(best),
                  style: const TextStyle(fontSize: 13, color: Night.soft)),
          ]),
        ]),
      ),
    );
  }
}

enum _Art { stars, rain, sound, letters, choices }

/// Small drawings of what each game looks like, on a 64 × 64 grid.
class _ArtPainter extends CustomPainter {
  const _ArtPainter(this.art);
  final _Art art;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64);
    final star = Paint()..color = Night.star;
    final white = Paint()..color = Colors.white;
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void letter(String t, Offset c, Color color) {
      final p = TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(
                fontFamily: 'LINESeedSansTH',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color)),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, c - Offset(p.width / 2, p.height / 2));
    }

    switch (art) {
      case _Art.stars:
        const points = [
          Offset(14, 42),
          Offset(30, 18),
          Offset(50, 26),
          Offset(40, 48)
        ];
        canvas.drawPath(
            Path()..addPolygon(points, true), line(Night.star, 1.5));
        for (final (i, p) in points.indexed) {
          canvas.drawCircle(p, i == 1 ? 5 : 4, star);
        }
      case _Art.rain:
        final tail = line(Night.outline, 2);
        canvas.drawLine(const Offset(18, 8), const Offset(18, 21), tail);
        canvas.drawLine(const Offset(33, 6), const Offset(33, 28), tail);
        canvas.drawLine(const Offset(48, 10), const Offset(48, 22), tail);
        canvas.drawCircle(const Offset(18, 31), 7, white);
        canvas.drawCircle(const Offset(48, 31), 7, white);
        canvas.drawCircle(const Offset(33, 41), 9, star);
      case _Art.sound:
        const bars = [(12.0, 4.0), (20.0, 12.0), (28.0, 18.0)];
        for (final (x, h) in [
          ...bars,
          (36.0, 8.0),
          (44.0, 12.0),
          (52.0, 4.0)
        ]) {
          canvas.drawLine(Offset(x, 32 - h), Offset(x, 32 + h),
              line(x == 28 || x == 36 ? Night.star : Colors.white, 2.5));
        }
      case _Art.letters:
        RRect box(double x, double y) => RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, 14, 16), const Radius.circular(4));
        canvas.drawRRect(box(8, 26), line(Colors.white, 2));
        canvas.drawRRect(box(42, 26), line(Colors.white, 2));
        canvas.drawRRect(box(25, 20), star);
        letter('a', const Offset(15, 33.5), Colors.white);
        letter('b', const Offset(32, 27.5), Night.ink);
        letter('c', const Offset(49, 33.5), Colors.white);
      case _Art.choices:
        for (final (i, y) in const [16.0, 28.0, 40.0].indexed) {
          final r = RRect.fromRectAndRadius(
              Rect.fromLTWH(14, y, 36, 8), const Radius.circular(4));
          canvas.drawRRect(r, i == 1 ? star : line(Colors.white, 2));
        }
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art;
}
