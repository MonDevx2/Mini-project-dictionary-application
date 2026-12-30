import 'package:flutter_test/flutter_test.dart';
import 'package:mini_project/core/app_state.dart';
import 'package:mini_project/data/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('finishing a game adds XP, starts a streak and tracks best score',
      () async {
    SharedPreferences.setMockInitialValues({});
    final app = await AppState.load();
    expect(app.level, 1);
    expect(app.streak, 0);

    expect(app.finishGame('rain', 120, xpEarned: 300), isTrue);
    expect(app.xp, 300);
    expect(app.level, 2);
    expect(app.streak, 1);
    expect(app.bestScore('rain'), 120);

    expect(app.finishGame('rain', 80, xpEarned: 10), isFalse);
    expect(app.bestScore('rain'), 120);
    expect(app.streak, 1, reason: 'same day does not extend the streak');
  });
}
