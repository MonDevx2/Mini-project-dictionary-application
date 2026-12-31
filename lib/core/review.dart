import 'dart:math';

/// How well a word came back when it was reviewed.
enum Recall { forgot, unsure, remembered }

/// How a saved word stands today; drives how bright its star is.
enum Memory { fading, learning, strong }

/// Days since 1970 of the local calendar date, so a review falls due at
/// midnight and never shifts with the time of day.
int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// The review schedule of one saved word. Each time the word is remembered it
/// moves a step up and waits longer; when it is forgotten it starts over.
class ReviewCard {
  const ReviewCard({this.step = 0, required this.due, this.reviews = 0});

  /// Days to wait at each step.
  static const intervals = [1, 2, 4, 8, 16, 35, 90, 180];

  /// From this step a word that is not due counts as well remembered.
  static const strongStep = 3;

  final int step;
  final int due; // dayNumber
  final int reviews;

  int stepAfter(Recall r) => switch (r) {
        Recall.forgot => 0,
        Recall.unsure => max(1, step),
        Recall.remembered => min(max(1, step) + 1, intervals.length - 1),
      };

  /// Days until the next review if the answer is [r].
  int daysAfter(Recall r) => intervals[stepAfter(r)];

  ReviewCard rate(Recall r, int today) => ReviewCard(
      step: stepAfter(r), due: today + daysAfter(r), reviews: reviews + 1);

  bool isDue(int today) => due <= today;

  Memory memory(int today) => isDue(today)
      ? Memory.fading
      : step >= strongStep
          ? Memory.strong
          : Memory.learning;

  List<int> toJson() => [step, due, reviews];

  /// Null when [json] is not something [toJson] wrote.
  static ReviewCard? fromJson(Object? json) {
    if (json is! List || json.length != 3 || json.any((e) => e is! int)) {
      return null;
    }
    return ReviewCard(
      step: (json[0] as int).clamp(0, intervals.length - 1),
      due: json[1] as int,
      reviews: json[2] as int,
    );
  }
}
