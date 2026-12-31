import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../screens/quiz_page.dart';
import '../widgets/common.dart';
import '../widgets/night.dart';
import 'constellation_game.dart';
import 'fill_game.dart';
import 'game_art.dart';
import 'game_fx.dart';
import 'game_sky.dart';
import 'game_ui.dart';
import 'listen_game.dart';
import 'speak_game.dart';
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
      _Game(s.starTitle, s.starDesc, s.skillSynonyms, GameArt.stars,
          GameLook.stars, ConstellationGame.id, const ConstellationGame()),
      _Game(s.rainTitle, s.rainDesc, s.skillMeaning, GameArt.rain,
          GameLook.rain, WordRainGame.id, const WordRainGame()),
      _Game(s.listenTitle, s.listenDesc, s.skillListening, GameArt.sound,
          GameLook.listen, ListenGame.id, const ListenGame()),
      _Game(s.speakTitle, s.speakDesc, s.skillSpeaking, GameArt.voice,
          GameLook.speak, SpeakGame.id, const SpeakGame()),
      _Game(s.fillTitle, s.fillDesc, s.skillUse, GameArt.gap, GameLook.fill,
          FillGame.id, const FillGame(),
          isNew: true),
      _Game(s.spellTitle, s.spellDesc, s.skillSpelling, GameArt.letters,
          GameLook.spell, SpellGame.id, const SpellGame()),
      _Game(s.quizTitle, s.quizDesc, s.skillMeaning, GameArt.choices,
          GameLook.quiz, QuizPage.id, const QuizPage()),
    ];

    return GameScaffold(
      look: GameLook.hub,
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
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
              child: Text(s.levelHint(app.gameLevel),
                  style: const TextStyle(fontSize: 14, color: Night.soft)),
            ),
            for (final (i, g) in games.indexed)
              FadeSlideIn(
                delay: Duration(milliseconds: 60 * i),
                child: _GameCard(g, best: app.bestScore(g.id)),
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
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE9A6), Night.star, Color(0xFFFFBC55)],
          stops: [0, 0.5, 1],
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x40FFD66B), blurRadius: 26, offset: Offset(0, 8)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: const _GoalSky(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Night.ink),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.goalTitle(goal),
                  style: const TextStyle(
                      fontSize: 21, height: 1.4, fontWeight: FontWeight.w800)),
              Text(s.goalProgress(done, goal),
                  style: const TextStyle(fontSize: 14, height: 1.4)),
              const SizedBox(height: 12),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: min(done, goal).toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => CustomPaint(
                    size: const Size(double.infinity, 28),
                    painter: _GoalPainter(v, goal)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Large pale stars in the corner of the goal card.
class _GoalSky extends CustomPainter {
  const _GoalSky();

  @override
  void paint(Canvas canvas, Size size) {
    final light = Paint()..color = Colors.white.withValues(alpha: 0.26);
    canvas.drawPath(
        starPath(Offset(size.width - 34, 28), 46, turn: 0.3), light);
    canvas.drawPath(
        starPath(Offset(size.width - 98, 16), 12, turn: -0.2), light);
    canvas.drawPath(sparklePath(Offset(size.width - 78, 52), 9, 0.2), light);
  }

  @override
  bool shouldRepaint(_GoalSky old) => false;
}

/// A star for each word of the goal; those reached are dark.
class _GoalPainter extends CustomPainter {
  const _GoalPainter(this.done, this.goal);
  final double done;
  final int goal;

  @override
  void paint(Canvas canvas, Size size) {
    final r = min(13.0, size.width / goal / 2);
    final y = size.height / 2;
    double x(num i) => r + i * (size.width - 2 * r) / (goal - 1);
    drawStarLine(canvas, Offset(x(0), y), Offset(x(goal - 1), y),
        Night.ink.withValues(alpha: 0.35),
        dashed: true);
    if (done > 1) {
      drawStarLine(canvas, Offset(x(0), y), Offset(x(done - 1), y), Night.ink,
          width: 3);
    }
    for (var i = 0; i < goal; i++) {
      final c = Offset(x(i), y);
      final v = (done - i).clamp(0.0, 1.0);
      canvas.drawPath(starPath(c, r), Paint()..color = const Color(0xFFB9791C));
      canvas.drawPath(
          starPath(c, r * 0.78), Paint()..color = const Color(0xFFFFEFC2));
      if (v == 0) continue;
      canvas.drawPath(starPath(c, r * (0.4 + 0.6 * v), turn: (1 - v) * 1.2),
          Paint()..color = const Color(0xFF2B2F8A));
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
  const _Game(this.title, this.desc, this.skill, this.art, this.look, this.id,
      this.page,
      {this.isNew = false});
  final String title;
  final String desc;
  final String skill;
  final GameArt art;
  final GameLook look;
  final String id;
  final Widget page;
  final bool isNew;
}

class _GameCard extends StatelessWidget {
  const _GameCard(this.game, {required this.best});
  final _Game game;
  final int best;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final look = game.look;
    final roomy = MediaQuery.sizeOf(context).width >=
        MediaQuery.textScalerOf(context).scale(350);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () => openGame(context, game.page),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color.lerp(look.bottom, look.glow, 0.25)!,
                Color.lerp(look.top, look.bottom, 0.55)!,
              ],
            ),
            border: Border.all(color: look.accent.withValues(alpha: 0.3)),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x4D060824),
                  blurRadius: 14,
                  offset: Offset(0, 6)),
            ],
          ),
          child: Row(children: [
            GamePicture(game.art, look),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(game.title,
                              style: const TextStyle(
                                  fontSize: 19,
                                  height: 1.35,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                      if (game.isNew && best == 0) ...[
                        const SizedBox(width: 8),
                        _newBadge(s),
                      ],
                    ]),
                    Text(game.desc,
                        style: const TextStyle(
                            fontSize: 14, height: 1.35, color: Night.soft)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 12, runSpacing: 2, children: [
                      _fact(
                          Icons.auto_awesome_rounded, game.skill, look.accent),
                      if (best > 0)
                        _fact(Icons.emoji_events_rounded, s.bestLabel(best),
                            Night.star),
                    ]),
                  ]),
            ),
            if (roomy) ...[
              const SizedBox(width: 8),
              Container(
                width: 40,
                height: 40,
                margin: const EdgeInsets.only(right: 4, bottom: 4),
                decoration: raised(look.accent, radius: 20, depth: 4),
                child: const Icon(Icons.play_arrow_rounded,
                    size: 26, color: Night.ink),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _newBadge(S s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
            color: Night.star, borderRadius: BorderRadius.circular(10)),
        child: Text(s.isNew,
            style: const TextStyle(
                fontSize: 12,
                height: 1.7,
                fontWeight: FontWeight.w700,
                color: Night.ink)),
      );

  Widget _fact(IconData icon, String text, Color color) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                  color: color)),
        ),
      ]);
}
