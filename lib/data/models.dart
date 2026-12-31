/// One meaning of a word, normalised from either the `eng2th` or `th2eng`
/// table of the LEXiTRON database.
class Sense {
  const Sense({
    required this.translation,
    this.partOfSpeech,
    this.synonyms = const [],
    this.relatedTranslations = const [],
    this.antonyms = const [],
    this.example,
    this.definition,
    this.classifier,
  });

  /// The meaning in the *other* language (Thai for an English headword).
  final String translation;
  final String? partOfSpeech;

  /// Synonyms in the headword's language.
  final List<String> synonyms;

  /// More translations in the other language.
  final List<String> relatedTranslations;
  final List<String> antonyms;
  final String? example;
  final String? definition;
  final String? classifier;
}

class WordEntry {
  const WordEntry({
    required this.word,
    required this.isEnglish,
    required this.senses,
  });

  final String word;
  final bool isEnglish;
  final List<Sense> senses;

  String get summary => senses
      .map((s) => s.translation)
      .where((t) => t.isNotEmpty)
      .toSet()
      .take(3)
      .join(', ');

  List<String> get partsOfSpeech =>
      senses.map((s) => s.partOfSpeech).whereType<String>().toSet().toList();
}

/// A lightweight row used for search suggestions.
class WordHit {
  const WordHit(this.word, this.preview, this.isEnglish);
  final String word;
  final String preview;
  final bool isEnglish;
}

/// Why a search shows something other than what was typed.
enum Correction { none, inflection, spelling }

class SearchResult {
  const SearchResult(this.hits, [this.correction = Correction.none]);
  final List<WordHit> hits;
  final Correction correction;
}

final RegExp _thai = RegExp(r'[\u0E00-\u0E7F]');

/// Thai text contains characters in the Thai Unicode block; anything else is
/// treated as English.
bool isThaiText(String text) => _thai.hasMatch(text);
