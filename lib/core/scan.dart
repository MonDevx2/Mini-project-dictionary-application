import 'package:flutter/services.dart';

/// A word in a picture. [box] is where it is, as parts of the picture's width
/// and height.
typedef ScannedWord = ({String text, Rect box});

/// Reads the words in the picture at [path] on the phone itself: with ML Kit
/// on Android and Vision on iOS, neither of which needs a network.
Future<List<ScannedWord>> readWords(String path) async {
  final found = await const MethodChannel('dictionary/scan')
      .invokeListMethod<Object?>('read', path);
  return [
    for (final w in found ?? const [])
      if (w
          case [
            final String text,
            final num left,
            final num top,
            final num right,
            final num bottom
          ])
        if (_letters.firstMatch(text)?[0] case final word?)
          (
            text: word.replaceAll('’', "'"),
            box: Rect.fromLTRB(left.toDouble(), top.toDouble(),
                right.toDouble(), bottom.toDouble())
          ),
  ];
}

/// Without the brackets, commas and quotes around it.
final _letters = RegExp("[A-Za-z]+(?:[-'’][A-Za-z]+)*");

/// The word at [at], or the one closest to it, but no further than [reach].
/// All are parts of a picture of this [size].
ScannedWord? wordAt(List<ScannedWord> words, Offset at, Size size,
    {double reach = 24}) {
  ScannedWord? best;
  var closest = reach;
  for (final w in words) {
    final r = Rect.fromLTRB(w.box.left * size.width, w.box.top * size.height,
        w.box.right * size.width, w.box.bottom * size.height);
    final near =
        Offset(at.dx.clamp(r.left, r.right), at.dy.clamp(r.top, r.bottom));
    final d = (near - at).distance;
    if (d < closest) (best, closest) = (w, d);
  }
  return best;
}
