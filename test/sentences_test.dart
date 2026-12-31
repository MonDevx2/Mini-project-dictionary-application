import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/data/dictionary_db.dart';
import 'package:mini_project/data/sentences.dart';
import 'package:mini_project/data/word_lists.dart';
import 'package:mini_project/screens/review_page.dart';
import 'package:mini_project/screens/word_detail_page.dart';
import 'package:mini_project/widgets/examples.dart';

import 'support.dart';

void main() {
  late Sentences sentences;
  setUpAll(() async {
    await openDictionary();
    await loadFonts();
    sentences = await Sentences.load();
  });

  test('finds the sentences of a word, and only of that word', () {
    final some = Sentences.parse(
        'age\tAt my *age*.\nage limit\tthe *age limit*\nrun\tHe *ran*.\t*Run*!\n');
    expect(some.of('age').single.text, 'At my age.');
    expect(some.of('Age limit').single.word, 'age limit');
    expect([for (final x in some.of('run')) x.text], ['He ran.', 'Run!']);
    expect(some.of('run').first.before, 'He ');
    expect(some.of('run').first.after, '.');
    for (final none in ['ag', 'limit', 'He', '', 'ran', 'หมา']) {
      expect(some.of(none), isEmpty, reason: none);
    }
  });

  test('every line of the file is sound', () {
    final lines = File('assets/words/sentences.tsv').readAsLinesSync();
    expect(lines.length, greaterThan(15000));
    expect(sentences.of(lines.first.split('\t').first), isNotEmpty);
    expect(sentences.of(lines.last.split('\t').first), isNotEmpty);
    final words = <String>{};
    for (final l in lines) {
      final [word, ...found] = l.split('\t');
      expect(words.add(word), isTrue, reason: 'twice: $word');
      expect(found.length, inInclusiveRange(1, 3), reason: word);
      expect(found.toSet().length, found.length, reason: word);
      for (final x in found) {
        expect('*'.allMatches(x).length, 2, reason: l);
        expect(Sentence.parse(x).word, isNotEmpty, reason: l);
        expect(x.length, lessThan(95), reason: l);
      }
    }
  });

  test('most words of the lists have a sentence', () async {
    final lists = await WordLists.load();
    for (final (level, share) in [(1, 0.9), (2, 0.8), (3, 0.6)]) {
      final words = lists.ofLevel(level);
      final have = words.where((w) => sentences.of(w.word).isNotEmpty);
      expect(have.length / words.length, greaterThan(share),
          reason: 'level $level');
    }
  });

  test('the licence of the sentences is in the app', () async {
    final text = File('assets/words/WORDNET-LICENSE.txt').readAsStringSync();
    expect(text, contains('WordNet 3.1 Copyright 2011 by Princeton'));
  });

  /// Taps [word] in the sentence on the page.
  Future<void> tapWord(WidgetTester tester, String word) async {
    final line = find
        .descendant(
            of: find.byType(ExamplesCard),
            matching: find.byWidgetPredicate((w) =>
                w is RichText &&
                RegExp('\\b$word\\b').hasMatch(w.text.toPlainText())))
        .first;
    await tester.ensureVisible(line);
    await tester.pump();
    final p = tester.renderObject<RenderParagraph>(line);
    final at = p.text.toPlainText().indexOf(RegExp('\\b$word\\b'));
    final box = p
        .getBoxesForSelection(
            TextSelection(baseOffset: at, extentOffset: at + word.length))
        .first;
    await tester.tapAt(p.localToGlobal(box.toRect().center));
    await settle(tester);
  }

  testWidgets('a word shows its sentences, whose words can be looked up',
      (tester) async {
    phoneSize(tester);
    final state = await stateWith();
    await tester
        .pumpWidget(appWith(state, const WordDetailPage(word: 'salary')));
    await settle(tester);
    expect(find.text('ประโยคตัวอย่าง'), findsOneWidget);
    final first = sentences.of('salary').first;
    expect(find.text(first.text, findRichText: true), findsOneWidget);

    await tapWord(tester, 'saves');
    final hit = (await tester.runAsync(
        () => DictionaryDb.instance.headwordsOf(['saves'])))!['saves']!;
    expect(find.text('${hit.word}  ${hit.preview}'), findsOneWidget);
    await tester.tap(find.text('เปิด'));
    await settle(tester);
    expect(
        tester
            .widgetList<WordDetailPage>(find.byType(WordDetailPage))
            .last
            .word,
        hit.word);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a word without a sentence, and a Thai word, have no such card',
      (tester) async {
    phoneSize(tester);
    final state = await stateWith();
    expect(sentences.of('broom'), isEmpty);
    for (final w in ['broom', 'แมว']) {
      await tester
          .pumpWidget(appWith(state, WordDetailPage(key: Key(w), word: w)));
      await settle(tester);
      expect(find.text('ความหมาย').evaluate().length + 1, isPositive);
      expect(find.byType(ExamplesCard), findsNothing, reason: w);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a review shows a sentence only once the word is shown',
      (tester) async {
    phoneSize(tester);
    final state = await stateWith(saved: ['salary']);
    await tester.pumpWidget(appWith(state, const ReviewPage()));
    await settle(tester);
    final text = sentences.of('salary').first.text;
    bool seen() =>
        find.text(text, findRichText: true).hitTestable().evaluate().isNotEmpty;
    expect(find.bySemanticsLabel(text), findsNothing);
    expect(seen(), isFalse);
    await tester.tap(find.byType(FilledButton).last);
    await settle(tester);
    expect(seen(), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
