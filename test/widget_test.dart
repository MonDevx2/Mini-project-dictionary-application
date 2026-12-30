import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/data/models.dart';

void main() {
  test('detects Thai text', () {
    expect(isThaiText('กิน'), isTrue);
    expect(isThaiText('run'), isFalse);
    expect(isThaiText('run กิน'), isTrue);
  });

  test('word entry summary de-duplicates translations', () {
    const e = WordEntry(word: 'run', isEnglish: true, senses: [
      Sense(translation: 'วิ่ง', partOfSpeech: 'VI'),
      Sense(translation: 'วิ่ง', partOfSpeech: 'VT'),
      Sense(translation: 'ไหล', partOfSpeech: 'VI'),
    ]);
    expect(e.summary, 'วิ่ง, ไหล');
    expect(e.partsOfSpeech, ['VI', 'VT']);
  });
}
