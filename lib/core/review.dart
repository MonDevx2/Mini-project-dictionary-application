import 'dart:math';

/// How well a word came back. [recognised] is an answer picked from a list in
/// a game: right, but weaker proof than producing the word.
enum Recall { forgot, unsure, recognised, remembered }

/// How a saved word stands today; drives how bright its star is.
enum Memory { fading, learning, strong }

/// Days since 1970 of the local calendar date, so a review falls due at
/// midnight and never shifts with the time of day.
int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// How memory fades, after FSRS-6 (github.com/open-spaced-repetition), with
/// the values its authors fitted to the reviews of many thousands of people.
///
/// [stability] is the number of days after which nine in ten such words are
/// still remembered; [difficulty] runs from 1 to 10. Someone whose memory
/// lasts longer or shorter than average has a pace above or below 1, which
/// stretches or shrinks every stability alike.
abstract final class Fsrs {
  static const _hardStart = 1.2931, _missedStart = 0.212;
  static const _d0 = 6.4133, _d1 = 0.8334, _dStep = 3.0194, _dBack = 0.001;
  static const _gain = 1.8722, _gainFade = 0.1666, _gainLate = 0.796;
  static const _lapse = 1.4835, _lapseD = 0.0614, _lapseS = 0.2629;
  static const _lapseLate = 1.6483, _hard = 0.6014;
  static const _shortA = 0.5425, _shortB = 0.0912;
  static const _decay = -0.1542;
  static final _factor = pow(0.9, 1 / _decay) - 1;

  /// A word that was just looked up and kept, or, if [missed], got wrong.
  static ({double stability, double difficulty}) start({bool missed = false}) =>
      (
        stability: missed ? _missedStart : _hardStart,
        difficulty: _firstDifficulty(missed ? 1 : 2),
      );

  static double _firstDifficulty(int grade) => _d0 - exp(_d1 * (grade - 1)) + 1;

  /// How likely a word is remembered after [waited] stabilities: 0.9 at 1.
  static double chance(double waited) =>
      pow(1 + _factor * waited, _decay).toDouble();

  static double nextDifficulty(double d, Recall r) {
    final grade = switch (r) {
      Recall.forgot => 1,
      Recall.unsure => 2,
      _ => 3,
    };
    final moved = d - _dStep * (grade - 3) * (10 - d) / 9;
    return (_dBack * _firstDifficulty(4) + (1 - _dBack) * moved)
        .clamp(1.0, 10.0);
  }

  /// The stability after a review on which the word had this [chance]. The
  /// less likely it was to be remembered, the more a right answer adds.
  static double nextStability(double s, double d, double chance, Recall r) =>
      r == Recall.forgot
          ? min(
              _lapse *
                  pow(d, -_lapseD) *
                  (pow(s + 1, _lapseS) - 1) *
                  exp((1 - chance) * _lapseLate),
              s / exp(_shortA * _shortB))
          : s *
              (1 +
                  exp(_gain) *
                      (11 - d) *
                      pow(s, -_gainFade) *
                      (exp((1 - chance) * _gainLate) - 1) *
                      (r == Recall.remembered ? 1 : _hard));

  /// The pace that explains [reviews] best. Each is given as how many
  /// stabilities it came after, negative if the word was forgotten.
  ///
  /// A few reviews say little, so the pace starts from the average, 1, and
  /// moves away from it only as reviews add up.
  static double pace(List<double> reviews) {
    const spread = 0.4, most = 1.1; // e^1.1 is 3
    var best = 0.0, bestFit = double.negativeInfinity;
    for (var i = -50; i <= 50; i++) {
      final x = most * i / 50;
      var fit = -x * x / (2 * spread * spread);
      for (final waited in reviews) {
        final p = chance(waited.abs() / exp(x));
        fit += log(waited > 0 ? p : 1 - p);
      }
      if (fit > bestFit) (best, bestFit) = (x, fit);
    }
    return exp(best);
  }
}

/// What is known about one saved word, and when it is reviewed next.
class ReviewCard {
  const ReviewCard({
    required this.due,
    required this.last,
    required this.stability,
    required this.difficulty,
    this.reviews = 0,
    this.lapses = 0,
  });

  /// A word that was just kept, by hand or because it was [missed] in a game.
  /// It comes back [wait] days later.
  factory ReviewCard.kept(int today, {bool missed = false, int wait = 1}) {
    final (:stability, :difficulty) = Fsrs.start(missed: missed);
    return ReviewCard(
        due: today + wait,
        last: today + wait - 1,
        stability: stability,
        difficulty: difficulty);
  }

  /// The longest wait, in days.
  static const maxWait = 365;

  /// From this stability a word that is not due counts as well remembered.
  static const strong = 7;

  /// The waits by step that versions before 3.3 used.
  static const _steps = [1, 2, 4, 8, 16, 35, 90, 180];

  final int due; // dayNumber
  final int last; // dayNumber of the last review, or of when it was kept
  final double stability;
  final double difficulty;
  final int reviews;

  /// How often it was forgotten.
  final int lapses;

  /// How many stabilities have passed since the last review.
  double waited(int today) => max(0, today - last) / stability;

  /// How likely the word is remembered now.
  double chance(int today, {double pace = 1}) =>
      Fsrs.chance(waited(today) / pace);

  ReviewCard rate(Recall r, int today, {double pace = 1}) {
    final forgot = r == Recall.forgot;
    final next =
        Fsrs.nextStability(stability, difficulty, chance(today, pace: pace), r);
    return ReviewCard(
      due: today +
          (forgot ? 1 : (next * pace).round().clamp(1, maxWait).toInt()),
      last: today,
      stability: next,
      difficulty: Fsrs.nextDifficulty(difficulty, r),
      reviews: reviews + 1,
      lapses: lapses + (forgot ? 1 : 0),
    );
  }

  bool isDue(int today) => due <= today;

  Memory memory(int today, {double pace = 1}) => isDue(today)
      ? Memory.fading
      : stability * pace >= strong
          ? Memory.strong
          : Memory.learning;

  List<num> toJson() => [
        due,
        last,
        double.parse(stability.toStringAsFixed(3)),
        double.parse(difficulty.toStringAsFixed(3)),
        reviews,
        lapses,
      ];

  /// With dates that can be right: one further away than any wait would never
  /// come.
  ReviewCard inReach(int today) => ReviewCard(
      due: due.clamp(0, today + maxWait),
      last: last.clamp(0, today + maxWait),
      stability: stability,
      difficulty: difficulty,
      reviews: reviews,
      lapses: lapses);

  /// Null when [json] is not something that this or an older version wrote.
  static ReviewCard? fromJson(Object? json) {
    switch (json) {
      case [
          final int due,
          final int last,
          final num stability,
          final num difficulty,
          final int reviews,
          final int lapses
        ]:
        return ReviewCard(
          due: due,
          last: last,
          stability: stability.toDouble().clamp(0.01, 36500),
          difficulty: difficulty.toDouble().clamp(1, 10),
          reviews: max(0, reviews),
          lapses: max(0, lapses),
        );
      case [final int step, final int due, final int reviews]:
        final kept = ReviewCard.kept(due - 1, missed: reviews > 0);
        final wait = _steps[step.clamp(0, _steps.length - 1)];
        return ReviewCard(
          due: due,
          last: due - wait,
          stability: step > 0 ? wait.toDouble() : kept.stability,
          difficulty: step > 0 ? 5 : kept.difficulty,
          reviews: max(0, reviews),
        );
    }
    return null;
  }
}
