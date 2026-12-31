import 'package:flutter/widgets.dart';

import 'app_state.dart';
import 'pronunciation.dart';

/// UI strings in Thai and English.
class S {
  const S._(this.th);
  final bool th;

  static S of(BuildContext context) =>
      S._(AppScope.of(context).languageCode == 'th');

  /// For texts that are shown outside the app.
  static S inLanguage(String code) => S._(code == 'th');

  String _(String thai, String english) => th ? thai : english;

  String get appName => _('พจนานุกรม', 'Dictionary');
  String get navSearch => _('ค้นหา', 'Search');
  String get navWords => _('คำของฉัน', 'My words');
  String get navGames => _('เกม', 'Games');
  String get navMe => _('ฉัน', 'Me');

  String get searchHint =>
      _('พิมพ์คำอังกฤษหรือไทย', 'Type an English or Thai word');
  String get wordOfDay => _('คำวันนี้', 'Word of the day');
  String get randomWord => _('สุ่มคำ', 'Random word');
  String get recent => _('ค้นล่าสุด', 'Recent searches');
  String get clear => _('ล้าง', 'Clear');
  String get noResults => _('ไม่พบคำที่ค้นหา', 'No matching words');
  String noResultsHint(String q) => _(
      'ลองพิมพ์แค่ต้นคำของ "$q" หรือค้นด้วยอีกภาษา',
      'Try just the start of "$q", or search in the other language');
  String didYouMean(String q) =>
      _('ไม่พบ $q หมายถึงคำนี้ใช่ไหม', 'No match for $q. Did you mean this?');
  String formOf(String q, String base) =>
      _('$q เป็นรูปผันของ $base', '$q is a form of $base');
  String get similarWords => _('คำใกล้เคียง', 'Similar words');
  // ---------- reviews ----------
  String wordsFading(int n) => _('$n คำเริ่มเลือนแล้ว',
      n == 1 ? '1 word is fading' : '$n words are fading');
  String reviewTime(int n) {
    final min = (n * 12 / 60).ceil();
    return _('ทบทวนตอนนี้ ใช้เวลาราว $min นาที',
        'Review now, about $min ${min == 1 ? 'minute' : 'minutes'}');
  }

  String get startReview => _('เริ่มทบทวน', 'Start review');
  String get reviewAction => _('ทบทวน', 'Review');
  String get allBright =>
      _('วันนี้ทุกคำยังสว่าง', 'Every word is still bright');
  String nextReview(int days) =>
      _('ถึงรอบทบทวน${_inDays(days)}', 'Next review ${_inDays(days)}');
  String _inDays(int d) => d <= 0
      ? _('วันนี้', 'today')
      : d == 1
          ? _('พรุ่งนี้', 'tomorrow')
          : _('ในอีก $d วัน', 'in $d days');
  String dueShort(int d) => d <= 0
      ? _('วันนี้', 'Today')
      : d == 1
          ? _('พรุ่งนี้', 'Tomorrow')
          : _('อีก $d วัน', 'In $d days');
  String get noWordsYet => _('ท้องฟ้ายังว่างอยู่', 'Your sky is still empty');
  String get noWordsYetHint => _(
      'เก็บคำที่อยากจำ แล้วแต่ละคำจะเป็นดาวหนึ่งดวง ถ้าเริ่มลืม ดาวจะหรี่ลง',
      'Keep a word and it becomes a star. When it starts to fade, review it.');
  String get findWord => _('หาคำแรก', 'Find a word');
  String get memStrong => _('จำแม่น', 'Strong');
  String get memLearning => _('กำลังจำ', 'Learning');
  String get memFading => _('เริ่มเลือน', 'Fading');
  String get viewSky => _('ดาว', 'Sky');
  String get viewList => _('รายการ', 'List');
  String get recallEnglish =>
      _('นึกคำอังกฤษให้ออกก่อนกดเฉลย', 'Recall the English word, then check');
  String get recallThai =>
      _('นึกคำไทยให้ออกก่อนกดเฉลย', 'Recall the Thai word, then check');
  String get reveal => _('เฉลย', 'Show answer');
  String get rateForgot => _('ลืม', 'Forgot');
  String get rateUnsure => _('ลังเล', 'Unsure');
  String get rateRemembered => _('จำได้', 'Got it');
  String get oneMoreTime => _('ลองอีกที', 'Once more');
  String get nextWord => _('คำต่อไป', 'Next word');
  String reviewDone(int bright) => bright == 0
      ? _('พรุ่งนี้มาลองใหม่', 'Try again tomorrow')
      : _(
          'กลับมาสว่าง $bright คำ',
          bright == 1
              ? '1 word is bright again'
              : '$bright words are bright again');
  String reviewMore(int n) => _('ทบทวนต่ออีก $n คำ',
      n == 1 ? 'Review 1 more word' : 'Review $n more words');
  String get goPlay => _('ไปเล่นเกมต่อ', 'Play a game');
  String get done => _('เสร็จแล้ว', 'Done');
  String timesReviewed(int n) => n == 0
      ? _('เก็บไว้ทบทวนแล้ว', 'Kept for review')
      : _('ทบทวนแล้ว $n รอบ', n == 1 ? 'Reviewed once' : 'Reviewed $n times');
  String chanceNow(double p) => _(
      'น่าจะจำได้ ${(p * 100).round()}%', '${(p * 100).round()}% likely known');
  String get scanTitle => _('สแกนคำ', 'Scan words');
  String get takePicture => _('ถ่ายรูป', 'Take a picture');
  String get choosePicture => _('เลือกรูปในเครื่อง', 'Choose a picture');
  String get removePicture => _('ลบรูป', 'Remove the picture');
  String get profilePicture => _('รูปโปรไฟล์', 'Profile picture');
  String get addProfilePicture => _('เพิ่มรูปโปรไฟล์', 'Add a profile picture');
  String get changeProfilePicture =>
      _('เปลี่ยนรูปโปรไฟล์', 'Change the profile picture');
  String get cropHint =>
      _('เลื่อนหรือซูมให้พอดีในวงกลม', 'Move or zoom to fit the circle');
  String get useThisPicture => _('ใช้รูปนี้', 'Use this picture');
  String get pictureUnreadable =>
      _('เปิดรูปนี้ไม่ได้', 'Could not open this picture');
  String get pictureUnreadableHint =>
      _('ลองเลือกรูปอื่น', 'Try another picture.');
  String get pictureNotSaved => _('บันทึกรูปไม่ได้ ดูว่าเครื่องยังมีที่ว่าง',
      'Could not save the picture. Check that your phone has room.');
  String get anotherPicture => _('ใช้รูปอื่น', 'Another picture');
  String get noPicture =>
      _('เปิดกล้องหรือรูปไม่ได้', 'Could not open the camera or pictures');
  String get scanFailed => _('อ่านรูปนี้ไม่ได้', 'Could not read this picture');
  String get noWordsInPicture =>
      _('ไม่พบคำภาษาอังกฤษในรูป', 'No English words in this picture');
  String get scanTip => _('ถ่ายให้ใกล้ขึ้น ตัวหนังสือชัดและไม่เอียง',
      'Go closer, with the text sharp and level.');
  String get tapAWord => _('แตะคำในรูปเพื่อดูความหมาย',
      'Tap a word in the picture to see what it means');
  // ---------- text from other apps ----------
  String get lookUpTitle => _('แปลจากแอปอื่น', 'From another app');
  String get lookUpSub => _(
      'เลือกข้อความ เช่น ใน Chrome แตะปุ่มสามจุด แล้วแตะ "แปลด้วย Dictionary" ถ้าไม่มีเมนูนี้ ให้แชร์ข้อความมาที่แอป',
      'Select text, for example in Chrome, tap the three dots and "Look up in Dictionary". An app without that menu can share the text instead');
  String get tapAWordInText => _('แตะคำในข้อความเพื่อดูความหมาย',
      'Tap a word in the text to see what it means');
  String get noWordsInText => _('ไม่มีคำให้แปล', 'No words to look up');
  String get lookUpTip => _('เลือกข้อความภาษาอังกฤษหรือไทยแล้วลองอีกครั้ง',
      'Select some English or Thai text and try again.');
  String textCut(int n) => _('ข้อความยาว แสดงแค่ $n ตัวอักษรแรก',
      'A long text. These are its first $n characters.');

  // ---------- the widget ----------
  String get widgetTitle => _('วิดเจ็ตคำวันนี้', 'Word of the day widget');
  String get widgetSub => _('ดูคำวันนี้และคำที่รอทบทวนบนหน้าจอหลัก',
      "Today's word and your reviews on the home screen");
  String get widgetByHand => _(
      'แตะหน้าจอหลักค้างไว้ เลือกวิดเจ็ต แล้วหา Dictionary',
      'Hold your home screen, choose Widgets, and look for Dictionary');
  String wordsWaiting(int n) =>
      _('$n คำรอทบทวน', n == 1 ? '1 word to review' : '$n words to review');

  String notInDictionary(String w) =>
      _('ไม่มีคำว่า $w ในพจนานุกรม', '$w is not in the dictionary');
  String worthKnowing(int n) =>
      _('คำน่ารู้ $n คำ', n == 1 ? '1 word to know' : '$n words to know');
  String get memoryTitle => _('ความจำของฉัน', 'My memory');
  String get memorySub => _('จำได้แค่ไหน และคำไหนลืมบ่อย',
      'How much you remember, and what you forget');
  String get noReviewsYet => _('ยังไม่มีผลทบทวน', 'No reviews yet');
  String get noReviewsYetHint => _(
      'ทบทวนคำที่เก็บไว้ก่อน แล้วแอปจะปรับรอบให้เข้ากับความจำของคุณ',
      'Review your words, and the app will fit the waits to your memory.');
  String rememberedOf(int n) => _(
      'จำได้จากการทบทวน $n ครั้งล่าสุด',
      n == 1
          ? 'Remembered in your last review'
          : 'Remembered in your last $n reviews');

  /// What the app does with the [pace] it has learned.
  String paceNote(double pace) {
    String times(double x) => x.toStringAsFixed(1);
    if (pace >= 1.05) {
      return _(
          'คุณจำได้นานกว่าคนทั่วไป แอปจึงเว้นรอบยาวขึ้น ${times(pace)} เท่า',
          'You remember for longer than most, so the waits are ${times(pace)} times as long.');
    }
    if (pace <= 0.95) {
      return _(
          'แอปให้ทบทวนถี่ขึ้น ${times(1 / pace)} เท่า เพื่อให้คุณจำได้ราว 9 ใน 10',
          'Reviews come ${times(1 / pace)} times as often, so that you remember about 9 words in 10.');
    }
    return _('แอปใช้รอบทบทวนเท่ากับคนทั่วไป', 'Your waits are the usual ones.');
  }

  String get nextDays => _('คำที่ต้องทบทวนใน 7 วัน', 'Words due in 7 days');
  String get hardWords => _('คำที่ลืมบ่อย', 'Words you keep forgetting');
  String timesForgotten(int n) => _('ลืม $n ครั้ง', 'Forgot $n times');

  /// [day] is 1 on a Monday, and may run on past Sunday.
  String weekday(int day) => _(
      const ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'][(day - 1) % 7],
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][(day - 1) % 7]);
  String get notKept => _('ยังไม่ได้เก็บคำนี้', 'Not kept yet');
  String get notKeptHint =>
      _('เก็บไว้แล้วจะถามให้ทบทวน', 'Keep it and it will come back for review');
  String get keep => _('เก็บคำนี้', 'Keep');
  String get kept => _('เก็บแล้ว', 'Kept');

  String get levelBasic => _('พื้นฐาน', 'Basic');
  String get levelGeneral => _('ทั่วไป', 'General');
  String get levelAdvanced => _('ขั้นสูง', 'Advanced');
  String levelName(int l) =>
      l == 1 ? levelBasic : (l == 2 ? levelGeneral : levelAdvanced);

  String starsOf(String w) => _('กลุ่มดาวของ $w', 'Constellation of $w');
  String get closeInMeaning => _('ความหมายใกล้กัน', 'Similar');
  String get oppositeMeaning => _('ตรงข้าม', 'Opposite');
  String get playFromWord => _('เล่นเกมจากคำนี้', 'Play with this word');

  String get meanings => _('ความหมาย', 'Meanings');
  String get synonyms => _('คำพ้อง', 'Synonyms');
  String get antonyms => _('คำตรงข้าม', 'Antonyms');
  String get related => _('คำแปลอื่น', 'Also');
  String get example => _('ตัวอย่างประโยค', 'Example');
  String get examples => _('ประโยคตัวอย่าง', 'Example sentences');
  String get examplesHint =>
      _('แตะคำในประโยคเพื่อดูความหมาย', 'Tap a word to see its meaning');
  String get definition => _('คำนิยาม', 'Definition');
  String get classifier => _('ลักษณนาม', 'Classifier');
  String get listen => _('ฟังเสียง', 'Listen');
  String get copy => _('คัดลอก', 'Copy');
  String get share => _('แชร์', 'Share');
  String get copied => _('คัดลอกไปยังคลิปบอร์ดแล้ว', 'Copied to clipboard');
  String addedToSaved(String w) => _(
      'เก็บ "$w" แล้ว เริ่มทบทวนพรุ่งนี้', 'Kept "$w". First review tomorrow');
  String removedFromSaved(String w) =>
      _('เอา "$w" ออกจากคำของฉันแล้ว', 'Removed "$w" from my words');
  String get open => _('เปิด', 'Open');
  String get notFound =>
      _('ไม่พบคำนี้ในพจนานุกรม', 'This word is not in the dictionary');

  String get historyTitle => _('ประวัติการค้นหา', 'Search history');
  String get historyEmpty =>
      _('ยังไม่มีประวัติการค้นหา', 'No search history yet');
  String get historyEmptyHint =>
      _('คำที่คุณเปิดดูจะแสดงที่นี่', 'Words you look up will appear here');
  String get filter => _('กรองรายการ', 'Filter list');
  String get sortNewest => _('ล่าสุดก่อน', 'Newest first');
  String get sortAz => _('เรียง A–Z / ก–ฮ', 'Alphabetical');
  String get clearAll => _('ลบทั้งหมด', 'Clear all');
  String get clearSavedQ =>
      _('ลบคำของฉันทั้งหมดหรือไม่?', 'Remove all my words?');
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

  String get quizTitle => _('ควิซ', 'Quiz');
  String get quizIntro => _('เลือกคำแปลที่ถูกต้อง 10 ข้อ',
      'Pick the right Thai meaning for 10 words');
  String get quizFromSaved => _('เฉพาะคำของฉัน', 'My words only');
  String get quizRandom => _('คละกับคำใหม่', 'Mixed with new words');
  String get quizNeedSaved => _(
      'เก็บคำอังกฤษอย่างน้อย 4 คำก่อน จึงจะเลือกแบบนี้ได้',
      'Keep at least 4 English words to use this mode');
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

  // ---------- games ----------
  String get gamesTitle => _('เกม', 'Games');
  String goalTitle(int n) =>
      _('วันนี้ตอบถูกให้ครบ $n คำ', 'Get $n words right today');
  String goalProgress(int done, int goal) => done >= goal
      ? _('ครบแล้ว วันนี้ได้ $done คำ', 'Done! $done words today')
      : _('เล่นเกมไหนก็นับ ได้แล้ว $done คำ', 'Any game counts. $done so far');
  String levelHint(int l) => l == 1
      ? _('คำที่ใช้บ่อยที่สุด เช่น happy, journey',
          'The most used words, such as happy and journey')
      : l == 2
          ? _('คำที่เจอในข่าวและหนังสือ เช่น borrow, generous',
              'Words from news and books, such as borrow and generous')
          : _('คำที่เจอไม่บ่อย เช่น arduous, affluent',
              'Less common words, such as arduous and affluent');
  String get skillMeaning => _('ความหมาย', 'Meaning');
  String get skillSynonyms => _('คำพ้อง', 'Synonyms');
  String get skillSpelling => _('สะกด', 'Spelling');
  String get skillListening => _('ฟัง', 'Listening');
  String get skillSpeaking => _('พูด', 'Speaking');
  String get skillUse => _('ใช้คำ', 'Usage');
  String get isNew => _('ใหม่', 'New');

  String get starTitle => _('กลุ่มดาวคำ', 'Constellations');
  String get starDesc =>
      _('ต่อคำที่ความหมายใกล้กัน', 'Join words that mean the same');
  String get starPrompt =>
      _('แตะคำที่ความหมายใกล้กับ ', 'Tap the words close to ');
  String starRound(int i, int n) => _('กลุ่มที่ $i/$n', 'Group $i/$n');
  String starFind(int n) => _('หาให้ครบ $n คำ', 'Find $n words');
  String get starFindHint =>
      _('คำตรงข้ามปนอยู่ด้วย ระวังแตะผิด', 'Watch out for opposites');
  String starRight(String w) => _('$w ใช่แล้ว', 'Yes, $w');
  String starRightHint(String hub, String t, int left) => _(
      'ใกล้กับ $hub ในความหมาย $t เหลืออีก $left คำ',
      'Close to $hub ($t). $left to go');
  String starOpposite(String hub, String t) =>
      _('ตรงข้ามกับ $hub ที่แปลว่า $t', 'The opposite of $hub ($t)');
  String starUnrelated(String hub, String t) =>
      _('ไม่เกี่ยวกับ $hub ที่แปลว่า $t', 'Not related to $hub ($t)');
  String starComplete(String w) => _('ครบกลุ่มดาว $w', '$w is complete');
  String starCompleteHint(String words, String t) =>
      _('$words ความหมายใกล้กันในแง่ $t', '$words can all mean $t');
  String get nextGroup => _('กลุ่มต่อไป', 'Next group');
  String means(String w, String t) => _('$w แปลว่า $t', '$w means $t');
  String isThe(String t, String w) => _('$t คือ $w', '$t is $w');
  String get landedFirst =>
      _('ตกถึงพื้นก่อน ไม่เป็นไร', 'It landed first. No problem');
  String get comesBack =>
      _('คำนี้จะกลับมาอีกครั้งในรอบนี้', 'This word comes back in this game');

  String get speakTitle => _('ฝึกพูด', 'Say It');
  String get speakDesc =>
      _('อ่านออกเสียงแล้วดูว่าชัดแค่ไหน', 'Read words out and see how clear');
  String get hearIt => _('ฟังตัวอย่าง', 'Hear it');
  String get sayIt => _('แตะแล้วอ่านออกเสียง', 'Tap and say it');
  String get listeningNow => _('กำลังฟัง พูดได้เลย', 'Listening, go ahead');
  String get stopListening => _('หยุดฟัง', 'Stop listening');
  String get skipWord => _('ข้ามคำนี้', 'Skip this word');
  String get sayAgain => _('พูดอีกครั้ง', 'Say it again');
  String get heardNothing => _(
      'ไม่ได้ยินเสียงคำนี้ ลองพูดดังขึ้น', 'Heard no word. Try a bit louder.');
  String get noSpeechNetwork => _(
      'ต้องต่อเน็ต หรือลงภาษาอังกฤษในระบบพิมพ์ด้วยเสียงของเครื่อง',
      "Go online, or add English to your phone's voice typing.");
  String get noMicrophone => _(
      'ใช้ไมโครโฟนไม่ได้ ดูว่าอนุญาตให้แอปใช้แล้ว และเครื่องพิมพ์ด้วยเสียงได้',
      'No microphone. Allow it for this app, and check that voice typing works on this phone.');
  String clearness(int percent, {required bool good}) => good
      ? _('ชัด $percent%', '$percent% clear')
      : percent >= 50
          ? _('ชัด $percent% เกือบแล้ว', '$percent% clear, nearly there')
          : _('ชัด $percent% ลองอีกที', '$percent% clear, try again');
  String heardAs(String text) => text.isEmpty
      ? heardNothing
      : _('ได้ยินเป็น "$text"', 'It sounded like "$text"');
  String saidWell(int n, int of) =>
      _('พูดชัด $n จาก $of คำ', 'You said $n of $of words clearly');
  String tip(Slip slip) => switch (slip) {
        Slip.r => _('เสียง r: ม้วนลิ้นขึ้น แต่ไม่แตะเพดานปาก',
            'For r, curl your tongue up without touching the roof of your mouth.'),
        Slip.l => _('เสียง l: แตะปลายลิ้นไว้หลังฟันบน',
            'For l, keep the tip of your tongue behind your top teeth.'),
        Slip.v => _('เสียง v: ฟันบนแตะริมฝีปากล่าง แล้วให้เสียงสั่น',
            'For v, touch your lower lip with your top teeth and hum.'),
        Slip.th => _('เสียง th: ปลายลิ้นอยู่ระหว่างฟัน แล้วเป่าลม',
            'For th, put the tip of your tongue between your teeth and blow.'),
        Slip.sh => _('เสียง sh: ห่อปากแล้วเป่าลมยาว ไม่กักลม',
            'For sh, round your lips and let the air flow without a stop.'),
        Slip.ch => _('เสียง ch: กักลมไว้ก่อน แล้วปล่อยออกสั้น ๆ',
            'For ch, hold the air for a moment, then let it go.'),
        Slip.ending => _('ออกเสียงตัวสะกดท้ายคำให้ครบ',
            'Say the last sound of the word too.'),
      };

  String get fillTitle => _('เติมคำในประโยค', 'Fill the Gap');
  String get fillDesc =>
      _('เลือกคำที่หายไปจากประโยค', 'Pick the word a sentence lacks');
  String get fillPrompt => _('คำไหนหายไป', 'Which word is missing?');
  String get fillBlank => _('ช่องว่าง', 'blank');
  String get fillAskHint => _('ใบ้คำแปล เหลือ 5 คะแนน', 'Hint, for 5 points');
  String get fillAgain => _('ยังไม่ใช่ ลองอีกครั้ง', 'Not that one, try again');
  String fillHint(String meaning) =>
      _('คำที่หายไปแปลว่า $meaning', 'It means $meaning');
  String fillPoints(int n) => _('ถูกต้อง +$n', 'Correct, +$n');
  String fillAnswer(String w) => _('คำตอบคือ $w', 'It was $w');
  String get nextSentence => _('ประโยคต่อไป', 'Next sentence');

  String get listenTitle => _('ฟังแล้วพิมพ์', 'Listen and Type');
  String get listenDesc =>
      _('ฟังเสียงแล้วพิมพ์คำที่ได้ยิน', 'Type the word you hear');
  String get listenHint => _('พิมพ์คำที่ได้ยิน', 'Type what you hear');
  String get listenSlow => _('ฟังช้าๆ', 'Slower');
  String get check => _('ตรวจ', 'Check');
  String youTyped(String w) => _('คุณพิมพ์ $w', 'You typed $w');
  String get noVoice => _(
      'ถ้าไม่ได้ยินเสียง ให้ติดตั้งเสียงภาษาอังกฤษในการตั้งค่าของเครื่อง',
      "Can't hear it? Install an English voice in your phone's settings");
  String get noMistakes => _('ไม่พลาดเลยสักคำ', 'No mistakes at all');
  String get xpLabel => _('XP ทั้งหมด', 'Total XP');
  String get statStreak => _('วันติดต่อกัน', 'Day streak');
  String get statKept => _('คำที่เก็บไว้', 'Words kept');
  String levelLabel(int n) => _('เลเวล $n', 'Level $n');
  String xpToNext(int n) => _('อีก $n XP ถึงเลเวลถัดไป', '$n XP to next level');
  String streakDays(int n) =>
      _('$n วันติดต่อกัน', n == 1 ? '1-day streak' : '$n-day streak');
  String get play => _('เล่น', 'Play');
  String bestLabel(int n) => _('สูงสุด $n', 'Best $n');
  String get rainTitle => _('ฝนคำศัพท์', 'Word Rain');
  String get rainDesc =>
      _('แตะคำแปลก่อนตกถึงพื้น', 'Tap the right meaning before it lands');
  String get spellTitle => _('สะกดคำ', 'Spell It');
  String get spellDesc =>
      _('เรียงตัวอักษรให้เป็นคำใน 60 วินาที', 'Unscramble words in 60 seconds');
  String get quizDesc =>
      _('เลือกคำแปลจาก 4 ตัวเลือก', 'Pick from four meanings');
  String get go => _('ไป!', 'Go!');
  String get score => _('คะแนน', 'Score');
  String levelUp(int n) => _('เลเวล $n!', 'Level $n!');
  String get gameOver => _('จบเกม', 'Game over');
  String get timeUp => _('หมดเวลา!', "Time's up!");
  String get newBest => _('สถิติใหม่!', 'New best!');
  String xpEarned(int n) => _('+$n XP', '+$n XP');
  String get wordsToReview =>
      _('เก็บไว้ทบทวนพรุ่งนี้', 'Kept for review tomorrow');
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
  String get remindTitle => _('เตือนให้ทบทวน', 'Remind me to review');
  String get remindSub => _('วันละครั้ง เฉพาะวันที่มีคำถึงรอบ',
      'Once a day, only when words are due');
  String get remindTime => _('เวลาเตือน', 'Time');
  String get ok => _('ตกลง', 'OK');
  String get hour => _('ชั่วโมง', 'Hour');
  String get minute => _('นาที', 'Minute');
  String get remindOffer =>
      _('ให้เตือนเมื่อมีคำถึงรอบไหม', 'Remind you when words are due?');
  String get turnOn => _('เปิดเตือน', 'Turn on');
  String remindOn(String time) =>
      _('จะเตือนราว $time', 'You will be reminded around $time');
  String get remindBlocked => _('เครื่องนี้ปิดการแจ้งเตือนของแอปอยู่',
      'Notifications from this app are off on this phone');
  String get openSettings => _('ตั้งค่า', 'Settings');

  String get backUp => _('สำรองคำของฉัน', 'Back up my words');
  String get backUpSub => _('ส่งเป็นข้อความไปเก็บไว้ พร้อมรอบทบทวนและ XP',
      'Send them as a text to keep elsewhere, with reviews and XP');
  String get nothingToBackUp =>
      _('ยังไม่มีคำให้สำรอง', 'There are no words to back up yet');
  String backupNote(int n, String date) => _(
      'คำของฉันในแอป Dictionary $n คำ สำรองเมื่อ $date\n'
          'ถ้าจะกู้คืน ให้คัดลอกข้อความนี้ทั้งหมด แล้วเปิดแอปไปที่ ฉัน > กู้คืนคำ',
      'My words in Dictionary: $n, backed up on $date\n'
          'To restore, copy all of this text, then open Me > Restore words');
  String get restore => _('กู้คืนคำ', 'Restore words');
  String get restoreSub =>
      _('นำข้อความที่สำรองไว้กลับเข้าแอป', 'Bring back a text you kept');
  String get restoreHow => _(
      'คัดลอกข้อความสำรองทั้งหมดมาก่อน แล้วกดวางและกู้คืน คำที่มีอยู่แล้วจะไม่หาย',
      'Copy the whole backup text first, then paste it here. '
          'The words you already have stay.');
  String get pasteRestore => _('วางและกู้คืน', 'Paste and restore');
  String get noBackup => _('ไม่พบข้อความสำรอง หรือคัดลอกมาไม่ครบ',
      'No backup found, or it was not copied completely');
  String restored(int n) => n == 0
      ? _('กู้คืนแล้ว ไม่มีคำใหม่', 'Restored. No new words')
      : _('กู้คืนแล้ว เพิ่ม $n คำ',
          n == 1 ? 'Restored 1 word' : 'Restored $n words');
  String get resetData => _('ล้างข้อมูลทั้งหมด', 'Reset all data');
  String get resetDataSub => _(
      'ลบคำที่เก็บไว้ ประวัติ การตั้งค่า และรูปโปรไฟล์',
      'Removes kept words, history, settings and your profile picture');
  String get resetQ => _('ล้างข้อมูลทั้งหมดหรือไม่?', 'Reset all app data?');
  // ---------- new versions of the app ----------
  String updateFound(String v) => _('มีเวอร์ชัน $v แล้ว', 'Version $v is out');
  String updateSize(int bytes) {
    final mb = (bytes / (1 << 20)).ceil();
    return _('ขนาด $mb MB คำที่เก็บไว้อยู่ครบ',
        '$mb MB. Your kept words stay as they are');
  }

  String get update => _('อัปเดต', 'Update');
  String updateLoading(int percent) =>
      _('กำลังโหลด $percent%', 'Downloading $percent%');
  String get stop => _('หยุด', 'Stop');
  String get tryAgain => _('ลองอีกครั้ง', 'Try again');
  String get notNow => _('ไว้ก่อน', 'Not now');
  String get updateInstalling => _(
      'กำลังติดตั้ง แอปจะปิดเอง แล้วเปิดใหม่ได้เลย',
      'Installing. The app closes by itself, then open it again');
  String get updateNotAllowed => _(
      'ครั้งแรก Android จะถามก่อนว่าให้แอปนี้ติดตั้งแอปได้ไหม '
          'เปิดสวิตช์ในการตั้งค่า แล้วกลับมาที่นี่',
      'The first time, Android wants you to allow this app to install apps. '
          'Turn it on in the settings, then come back');
  String get updateOtherKey => _(
      'ติดตั้งทับเวอร์ชันนี้ไม่ได้ เพราะเซ็นด้วยคนละกุญแจ '
          'สำรองคำในหน้าฉันก่อน แล้วลบแอปและลงใหม่จากหน้าดาวน์โหลด',
      'It cannot go over this version, because the signing key is different. '
          'Back up your words on the Me page, then remove the app and install '
          'it again from the download page');
  String get updatePage => _('เปิดหน้าดาวน์โหลด', 'Open the download page');
  String get updateNoDownload => _('โหลดไม่สำเร็จ เช็กเน็ตแล้วลองอีกครั้ง',
      'The download failed. Check your connection and try again');
  String get updateNoInstall => _(
      'Android ติดตั้งให้ไม่ได้ ลองลงเองจากหน้าดาวน์โหลด',
      'Android could not install it. Try it from the download page');
  String get updateCheck => _('เช็กเวอร์ชันใหม่', 'Check for a new version');
  String get updateNone => _('เป็นเวอร์ชันล่าสุดแล้ว', 'This is the latest');
  String get updateNoAnswer => _('เช็กไม่ได้ ลองอีกครั้งตอนมีเน็ต',
      'Could not check. Try again when online');
  String get updateAuto => _('เช็กเองตอนเปิดแอป', 'Check when the app opens');
  String get updateAutoSub => _('ใช้เน็ตเฉพาะตอนเช็กและโหลดจาก GitHub',
      'Goes online only to check and download from GitHub');
  String get about => _('เกี่ยวกับ', 'About');
  String get version => _('เวอร์ชัน', 'Version');
  String get dataSource => _(
      'คำศัพท์จาก LEXiTRON (NECTEC) ระดับคำจาก wordfreq (CC BY-SA 4.0) '
          'ประโยคอังกฤษจาก WordNet 3.1 (Princeton University)',
      'Words from LEXiTRON (NECTEC), levels from wordfreq (CC BY-SA 4.0), '
          'English sentences from WordNet 3.1 (Princeton University)');
  String get licences => _('สัญญาอนุญาต', 'Licences');
}
