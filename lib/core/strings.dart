import 'package:flutter/widgets.dart';

import 'app_state.dart';

/// UI strings in Thai and English.
class S {
  const S._(this.th);
  final bool th;

  static S of(BuildContext context) =>
      S._(AppScope.of(context).languageCode == 'th');

  String _(String thai, String english) => th ? thai : english;

  String get appName => _('พจนานุกรม', 'Dictionary');
  String get appTagline =>
      _('อังกฤษ – ไทย ฉบับพกพา', 'English – Thai, in your pocket');
  String greeting(int hour) => hour < 12
      ? _('อรุณสวัสดิ์', 'Good morning')
      : hour < 17
          ? _('สวัสดีตอนบ่าย', 'Good afternoon')
          : _('สวัสดีตอนเย็น', 'Good evening');
  String get navSearch => _('ค้นหา', 'Search');
  String get navSaved => _('ที่ชอบ', 'Saved');
  String get navHistory => _('ประวัติ', 'History');
  String get navQuiz => _('เกม', 'Games');
  String get navSettings => _('ตั้งค่า', 'Settings');

  String get searchHint =>
      _('พิมพ์คำภาษาอังกฤษหรือไทย', 'Type an English or Thai word');
  String get wordOfDay => _('คำศัพท์ประจำวัน', 'Word of the day');
  String get randomWord => _('สุ่มคำ', 'Random word');
  String get recent => _('ค้นหาล่าสุด', 'Recent searches');
  String get clear => _('ล้าง', 'Clear');
  String get noResults => _('ไม่พบคำที่ค้นหา', 'No matching words');
  String noResultsHint(String q) => _('ลองตรวจตัวสะกดของ "$q" อีกครั้ง',
      'Check the spelling of "$q" and try again');
  String get statsWords => _('คำศัพท์', 'words');
  String get statsSaved => _('คำที่บันทึก', 'saved');
  String get statsSearched => _('คำที่ค้นหา', 'looked up');
  String get startPractice => _('เล่นเกมคำศัพท์', 'Play word games');
  String get startPracticeSub =>
      _('ฝนคำศัพท์ · สะกดคำ · ควิซ', 'Word Rain · Spell It · Quiz');

  String get meanings => _('ความหมาย', 'Meanings');
  String get synonyms => _('คำพ้อง', 'Synonyms');
  String get antonyms => _('คำตรงข้าม', 'Antonyms');
  String get related => _('คำแปลอื่น', 'Also');
  String get example => _('ตัวอย่างประโยค', 'Example');
  String get definition => _('คำนิยาม', 'Definition');
  String get classifier => _('ลักษณนาม', 'Classifier');
  String get listen => _('ฟังเสียง', 'Listen');
  String get copy => _('คัดลอก', 'Copy');
  String get share => _('แชร์', 'Share');
  String get save => _('บันทึก', 'Save');
  String get saved => _('บันทึกแล้ว', 'Saved');
  String get copied => _('คัดลอกไปยังคลิปบอร์ดแล้ว', 'Copied to clipboard');
  String addedToSaved(String w) =>
      _('เพิ่ม "$w" ในรายการที่ชอบแล้ว', 'Added "$w" to saved words');
  String removedFromSaved(String w) =>
      _('นำ "$w" ออกจากรายการที่ชอบแล้ว', 'Removed "$w" from saved words');
  String get notFound =>
      _('ไม่พบคำนี้ในพจนานุกรม', 'This word is not in the dictionary');
  String senseCount(int n) =>
      _('$n ความหมาย', n == 1 ? '1 meaning' : '$n meanings');

  String get savedTitle => _('คำที่ชอบ', 'Saved words');
  String get historyTitle => _('ประวัติการค้นหา', 'Search history');
  String get savedEmpty => _('ยังไม่มีคำที่บันทึก', 'No saved words yet');
  String get savedEmptyHint => _('แตะ ☆ ในหน้าคำศัพท์เพื่อบันทึกไว้ทบทวน',
      'Tap ☆ on any word to keep it here');
  String get historyEmpty =>
      _('ยังไม่มีประวัติการค้นหา', 'No search history yet');
  String get historyEmptyHint =>
      _('คำที่คุณเปิดดูจะแสดงที่นี่', 'Words you look up will appear here');
  String get filter => _('กรองรายการ', 'Filter list');
  String get sortNewest => _('ล่าสุดก่อน', 'Newest first');
  String get sortAz => _('เรียง A–Z / ก–ฮ', 'Alphabetical');
  String get clearAll => _('ลบทั้งหมด', 'Clear all');
  String get clearSavedQ =>
      _('ลบคำที่ชอบทั้งหมดหรือไม่?', 'Remove all saved words?');
  String get clearHistoryQ =>
      _('ลบประวัติการค้นหาทั้งหมดหรือไม่?', 'Clear all search history?');
  String get cannotUndo =>
      _('การกระทำนี้ไม่สามารถย้อนกลับได้', 'This cannot be undone.');
  String get cancel => _('ยกเลิก', 'Cancel');
  String get delete => _('ลบ', 'Delete');
  String get undo => _('เลิกทำ', 'Undo');
  String deleted(String w) => _('ลบ "$w" แล้ว', 'Deleted "$w"');
  String get allCleared => _('ลบรายการทั้งหมดแล้ว', 'All items cleared');
  String itemCount(int n) => _('$n รายการ', n == 1 ? '1 item' : '$n items');

  String get quizTitle => _('ทบทวนคำศัพท์', 'Practice');
  String get quizIntro => _(
      'เลือกคำแปลที่ถูกต้อง 10 ข้อ จากคำที่คุณบันทึกหรือคำสุ่ม',
      'Pick the right Thai meaning for 10 words, from your saved list or at random.');
  String get quizFromSaved => _('จากคำที่บันทึก', 'From saved words');
  String get quizRandom => _('คำสุ่ม', 'Random words');
  String get quizNeedSaved => _(
      'บันทึกอย่างน้อย 4 คำ (ภาษาอังกฤษ) เพื่อใช้โหมดนี้',
      'Save at least 4 English words to use this mode');
  String get quizStart => _('เริ่ม', 'Start');
  String quizProgress(int i, int n) => _('ข้อ $i จาก $n', 'Question $i of $n');
  String get quizQuestion => _('คำนี้แปลว่าอะไร?', 'What does this word mean?');
  String get next => _('ถัดไป', 'Next');
  String get finish => _('ดูผล', 'See result');
  String get correct => _('ถูกต้อง!', 'Correct!');
  String get wrong => _('ยังไม่ถูก', 'Not quite');
  String get quizDone => _('ทำเสร็จแล้ว!', 'All done!');
  String quizScore(int s, int n) =>
      _('คุณตอบถูก $s จาก $n ข้อ', 'You got $s out of $n right');
  String get playAgain => _('เล่นอีกครั้ง', 'Play again');
  String get bestScore => _('คะแนนดีที่สุด', 'Best score');
  String get review => _('ทบทวนข้อที่ผิด', 'Words to review');

  // ---------- games ----------
  String get gamesTitle => _('เกมคำศัพท์', 'Word games');
  String get gamesSub => _('เล่นสนุก ได้ XP และจำคำศัพท์ได้มากขึ้น',
      'Play, earn XP and remember more words');
  String levelLabel(int n) => _('เลเวล $n', 'Level $n');
  String xpToNext(int n) => _('อีก $n XP ถึงเลเวลถัดไป', '$n XP to next level');
  String streakDays(int n) =>
      _('$n วันติดต่อกัน', n == 1 ? '1-day streak' : '$n-day streak');
  String get play => _('เล่น', 'Play');
  String bestLabel(int n) => _('สูงสุด $n', 'Best $n');
  String get rainTitle => _('ฝนคำศัพท์', 'Word Rain');
  String get rainDesc => _('แตะฟองคำแปลที่ถูกต้องก่อนตกถึงพื้น',
      'Pop the right meaning before it hits the ground');
  String get spellTitle => _('สะกดคำ', 'Spell It');
  String get spellDesc => _('เรียงตัวอักษรให้เป็นคำจากความหมาย ภายใน 60 วินาที',
      'Unscramble the English word from its meaning in 60 seconds');
  String get quizDesc =>
      _('ปรนัย 4 ตัวเลือก 10 ข้อ', '10 multiple-choice questions');
  String get ready => _('พร้อมไหม?', 'Ready?');
  String get go => _('ไป!', 'Go!');
  String get score => _('คะแนน', 'Score');
  String get combo => _('คอมโบ', 'Combo');
  String levelUp(int n) => _('เลเวล $n!', 'Level $n!');
  String get gameOver => _('จบเกม', 'Game over');
  String get timeUp => _('หมดเวลา!', "Time's up!");
  String get newBest => _('สถิติใหม่!', 'New best!');
  String xpEarned(int n) => _('+$n XP', '+$n XP');
  String get wordsToReview => _('คำที่ควรทบทวน', 'Words to review');
  String get exit => _('ออก', 'Exit');
  String get paused => _('หยุดชั่วคราว', 'Paused');
  String get resume => _('เล่นต่อ', 'Resume');
  String get hint => _('ใบ้', 'Hint');
  String get skip => _('ข้าม', 'Skip');
  String get shuffle => _('สลับ', 'Shuffle');
  String get spellPrompt =>
      _('สะกดคำภาษาอังกฤษของ', 'Spell the English word for');
  String wordsSolved(int n) =>
      _('สะกดถูก $n คำ', n == 1 ? '1 word solved' : '$n words solved');
  String letters(int n) => _('$n ตัวอักษร', '$n letters');
  String get howToPlay => _('วิธีเล่น', 'How to play');

  String get appearance => _('การแสดงผล', 'Appearance');
  String get theme => _('ธีม', 'Theme');
  String get themeSystem => _('ตามระบบ', 'System');
  String get themeLight => _('สว่าง', 'Light');
  String get themeDark => _('มืด', 'Dark');
  String get accent => _('สีหลัก', 'Accent colour');
  String get textSize => _('ขนาดตัวอักษร', 'Text size');
  String get language => _('ภาษาของแอป', 'App language');
  String get speech => _('เสียงอ่าน', 'Speech');
  String get speechRate => _('ความเร็วในการอ่าน', 'Speaking speed');
  String get testVoice => _('ทดสอบเสียง', 'Test voice');
  String get data => _('ข้อมูล', 'Data');
  String get saveHistory => _('บันทึกประวัติการค้นหา', 'Keep search history');
  String get resetData => _('ล้างข้อมูลทั้งหมด', 'Reset all data');
  String get resetDataSub => _('ลบคำที่ชอบ ประวัติ และการตั้งค่า',
      'Removes saved words, history and settings');
  String get resetQ => _('ล้างข้อมูลทั้งหมดหรือไม่?', 'Reset all app data?');
  String get about => _('เกี่ยวกับ', 'About');
  String get version => _('เวอร์ชัน', 'Version');
  String get dataSource => _(
      'ข้อมูลคำศัพท์จาก LEXiTRON (NECTEC)', 'Word data from LEXiTRON (NECTEC)');
}
