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
  String get recent => _('ค้นหาล่าสุด', 'Recent searches');
  String get clear => _('ล้าง', 'Clear');
  String get noResults => _('หาคำนี้ไม่เจอ', 'No matching words');
  String noResultsHint(String q) => _(
      'ลองพิมพ์แค่ไม่กี่ตัวแรกของ "$q" หรือค้นด้วยอีกภาษา',
      'Try just the start of "$q", or search in the other language');
  String didYouMean(String q) => _('ไม่มีคำว่า $q หมายถึงคำนี้หรือเปล่า',
      'No match for $q. Did you mean this?');
  String formOf(String q, String base) =>
      _('$q มาจากคำว่า $base', '$q is a form of $base');
  String get similarWords => _('คำใกล้เคียง', 'Similar words');
  // ---------- reviews ----------
  String wordsFading(int n) => _('ได้เวลาทบทวน $n คำ',
      n == 1 ? '1 word is fading' : '$n words are fading');
  String reviewTime(int n) {
    final min = (n * 12 / 60).ceil();
    return _('ใช้เวลาแค่ประมาณ $min นาที',
        'Review now, about $min ${min == 1 ? 'minute' : 'minutes'}');
  }

  String get startReview => _('เริ่มทบทวน', 'Start review');
  String get reviewAction => _('ทบทวน', 'Review');
  String get allBright =>
      _('วันนี้ไม่มีคำต้องทบทวน', 'Every word is still bright');
  String nextReview(int days) => days <= 0
      ? _('ถึงเวลาทบทวนแล้ว', 'Time to review')
      : _('ทบทวนครั้งต่อไป${_inDays(days)}', 'Next review ${_inDays(days)}');
  String _inDays(int d) =>
      d == 1 ? _('พรุ่งนี้', 'tomorrow') : _('ในอีก $d วัน', 'in $d days');
  String dueShort(int d) => d <= 0
      ? _('วันนี้', 'Today')
      : d == 1
          ? _('พรุ่งนี้', 'Tomorrow')
          : _('อีก $d วัน', 'In $d days');
  String get noWordsYet => _('ยังไม่มีคำที่เก็บไว้', 'Your sky is still empty');
  String get noWordsYetHint => _(
      'เก็บคำที่อยากจำไว้ แต่ละคำจะกลายเป็นดาวบนฟ้า พอใกล้ลืม ดาวจะค่อย ๆ หรี่ลง',
      'Keep a word and it becomes a star. When it starts to fade, review it.');
  String get findWord => _('หาคำแรกเลย', 'Find a word');
  String get memStrong => _('จำแม่น', 'Strong');
  String get memLearning => _('เริ่มจำได้', 'Learning');
  String get memFading => _('ใกล้ลืม', 'Fading');
  String get viewSky => _('ดาว', 'Sky');
  String get viewList => _('รายการ', 'List');
  String get recallEnglish => _('ลองนึกคำภาษาอังกฤษดูก่อน แล้วค่อยกดเฉลย',
      'Recall the English word, then check');
  String get recallThai =>
      _('ลองนึกคำแปลดูก่อน แล้วค่อยกดเฉลย', 'Recall the Thai word, then check');
  String get reveal => _('เฉลย', 'Show answer');
  String get rateForgot => _('ลืม', 'Forgot');
  String get rateUnsure => _('ไม่แน่ใจ', 'Unsure');
  String get rateRemembered => _('จำได้', 'Got it');
  String get oneMoreTime => _('ลองอีกที', 'Once more');
  String get nextWord => _('คำต่อไป', 'Next word');
  String reviewDone(int bright) => bright == 0
      ? _('ไม่เป็นไร พรุ่งนี้มาลองใหม่', 'Try again tomorrow')
      : _(
          'เก่งมาก จำได้ $bright คำ',
          bright == 1
              ? '1 word is bright again'
              : '$bright words are bright again');
  String reviewMore(int n) => _('ทบทวนต่ออีก $n คำ',
      n == 1 ? 'Review 1 more word' : 'Review $n more words');
  String get goPlay => _('ไปเล่นเกมต่อ', 'Play a game');
  String get done => _('เสร็จแล้ว', 'Done');
  String timesReviewed(int n) => n == 0
      ? _('เก็บแล้ว ยังไม่เคยทบทวน', 'Kept for review')
      : _('ทบทวนไปแล้ว $n ครั้ง',
          n == 1 ? 'Reviewed once' : 'Reviewed $n times');
  String chanceNow(double p) => _(
      'โอกาสจำได้ ${(p * 100).round()}%', '${(p * 100).round()}% likely known');
  String get scanTitle => _('สแกนคำ', 'Scan words');
  String get takePicture => _('ถ่ายรูป', 'Take a picture');
  String get choosePicture => _('เลือกจากคลังรูป', 'Choose a picture');
  String get removePicture => _('ลบรูป', 'Remove the picture');
  String get profilePicture => _('รูปโปรไฟล์', 'Profile picture');
  String get addProfilePicture => _('เพิ่มรูปโปรไฟล์', 'Add a profile picture');
  String get changeProfilePicture =>
      _('เปลี่ยนรูปโปรไฟล์', 'Change the profile picture');
  String get cropHint =>
      _('เลื่อนหรือซูมรูปให้พอดีวงกลม', 'Move or zoom to fit the circle');
  String get useThisPicture => _('ใช้รูปนี้', 'Use this picture');
  String get pictureUnreadable =>
      _('เปิดรูปนี้ไม่ได้', 'Could not open this picture');
  String get pictureUnreadableHint =>
      _('ลองเลือกรูปอื่นดู', 'Try another picture.');
  String get pictureNotSaved => _('บันทึกรูปไม่สำเร็จ พื้นที่ในเครื่องอาจเต็ม',
      'Could not save the picture. Check that your phone has room.');
  String get anotherPicture => _('เลือกรูปอื่น', 'Another picture');
  String get noPicture => _(
      'เปิดกล้องหรือคลังรูปไม่ได้', 'Could not open the camera or your photos');
  String get scanFailed =>
      _('อ่านข้อความในรูปนี้ไม่ได้', 'Could not read this picture');
  String get noWordsInPicture =>
      _('ไม่เจอคำภาษาอังกฤษในรูปนี้', 'No English words in this picture');
  String get scanTip => _('ลองถ่ายใกล้ขึ้นอีกนิด ให้ตัวหนังสือชัดและไม่เอียง',
      'Move closer, and keep the text sharp and level.');
  String get tapAWord => _('แตะคำในรูปเพื่อดูความหมาย',
      'Tap a word in the picture to see what it means');
  // ---------- text from other apps ----------
  String get lookUpTitle => _('แปลจากแอปอื่น', 'From another app');
  String get lookUpSub => _(
      'เลือกข้อความแล้วแตะ "แปลด้วย Dictionary" ใน Chrome เมนูนี้อยู่หลังปุ่มสามจุด ถ้าไม่มี ให้กดแชร์ข้อความมาที่แอปนี้แทน',
      'Select text and tap "Look up in Dictionary". In Chrome it is behind the three dots. If it is not there, share the text to this app instead');
  String get tapAWordInText => _('แตะคำในข้อความเพื่อดูความหมาย',
      'Tap a word in the text to see what it means');
  String get noWordsInText => _('ไม่มีคำให้แปล', 'No words to look up');
  String get lookUpTip => _('ลองเลือกข้อความภาษาอังกฤษหรือไทยใหม่อีกครั้ง',
      'Select some English or Thai text and try again.');
  String textCut(int n) => _('ข้อความยาวเกินไป เลยแสดงแค่ $n ตัวอักษรแรก',
      'A long text. These are its first $n characters.');

  // ---------- the widget ----------
  String get widgetTitle => _('วิดเจ็ตคำวันนี้', 'Word of the day widget');
  String get widgetSub => _('ดูคำวันนี้และคำที่ต้องทบทวนได้จากหน้าจอหลัก',
      "Today's word and your reviews on the home screen");
  String get widgetByHand => _(
      'แตะค้างที่หน้าจอหลัก เลือก "วิดเจ็ต" แล้วหา Dictionary',
      'Hold your home screen, choose Widgets, and look for Dictionary');
  String wordsWaiting(int n) =>
      _('รอทบทวน $n คำ', n == 1 ? '1 word to review' : '$n words to review');

  String notInDictionary(String w) =>
      _('ไม่มีคำว่า $w ในพจนานุกรม', '$w is not in the dictionary');
  String worthKnowing(int n) =>
      _('คำน่ารู้ $n คำ', n == 1 ? '1 word to know' : '$n words to know');
  String get memoryTitle => _('ความจำของฉัน', 'My memory');
  String get memorySub => _('ดูว่าจำได้แค่ไหน และลืมคำไหนบ่อย',
      'How much you remember, and what you forget');
  String get noReviewsYet => _('ยังไม่เคยทบทวน', 'No reviews yet');
  String get noReviewsYetHint => _(
      'พอเริ่มทบทวนคำที่เก็บไว้ แอปจะปรับรอบทบทวนให้เหมาะกับความจำของคุณ',
      'Start reviewing, and the app will fit the timing to your memory.');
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
          'คุณจำได้นานกว่าคนทั่วไป แอปเลยเว้นช่วงทบทวนให้นานขึ้น ${times(pace)} เท่า',
          'You remember for longer than most people, so the breaks between reviews are ${times(pace)} times as long.');
    }
    if (pace <= 0.95) {
      return _(
          'แอปจะชวนทบทวนถี่ขึ้น ${times(1 / pace)} เท่า เพื่อให้คุณจำได้ราว 9 ใน 10 คำ',
          'Reviews come ${times(1 / pace)} times as often, so that you remember about 9 words in 10.');
    }
    return _(
        'ตอนนี้ใช้รอบทบทวนแบบปกติ', 'Your reviews come at the usual pace.');
  }

  String get nextDays =>
      _('คำที่ต้องทบทวนใน 7 วันนี้', 'Due in the next 7 days');
  String get hardWords => _('คำที่ลืมบ่อย', 'Words you keep forgetting');
  String timesForgotten(int n) => _('ลืม $n ครั้ง', 'Forgot $n times');

  /// [day] is 1 on a Monday, and may run on past Sunday.
  String weekday(int day) => _(
      const ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'][(day - 1) % 7],
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][(day - 1) % 7]);
  String get notKept => _('ยังไม่ได้เก็บคำนี้', 'Not kept yet');
  String get notKeptHint => _('เก็บไว้ แล้วแอปจะชวนทบทวนเป็นระยะ',
      'Keep it and it will come back for review');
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
  String get playFromWord => _('เล่นเกมกับคำนี้', 'Play with this word');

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
  String get copied => _('คัดลอกแล้ว', 'Copied to clipboard');
  String addedToSaved(String w) => _(
      'เก็บ "$w" แล้ว เริ่มทบทวนพรุ่งนี้', 'Kept "$w". First review tomorrow');
  String removedFromSaved(String w) =>
      _('เอา "$w" ออกจากคำของฉันแล้ว', 'Removed "$w" from my words');
  String get open => _('เปิด', 'Open');
  String get notFound =>
      _('ไม่มีคำนี้ในพจนานุกรม', 'This word is not in the dictionary');

  String get historyTitle => _('ประวัติการค้นหา', 'Search history');
  String get historyEmpty =>
      _('ยังไม่มีประวัติการค้นหา', 'No search history yet');
  String get historyEmptyHint =>
      _('คำที่เปิดดูจะมาอยู่ตรงนี้', 'Words you look up will appear here');
  String get filter => _('ค้นในรายการ', 'Filter list');
  String get sortNewest => _('ล่าสุดก่อน', 'Newest first');
  String get sortAz => _('เรียง A–Z / ก–ฮ', 'Alphabetical');
  String get clearAll => _('ลบทั้งหมด', 'Clear all');
  String get clearSavedQ =>
      _('ลบคำของฉันทั้งหมดเลยไหม', 'Remove all my words?');
  String get clearHistoryQ =>
      _('ลบประวัติการค้นหาทั้งหมดเลยไหม', 'Clear all search history?');
  String get cannotUndo => _('ลบแล้วเอากลับมาไม่ได้', 'This cannot be undone.');
  String get cancel => _('ยกเลิก', 'Cancel');
  String get delete => _('ลบ', 'Delete');
  String get undo => _('เลิกทำ', 'Undo');
  String deleted(String w) => _('ลบ "$w" แล้ว', 'Deleted "$w"');
  String get allCleared => _('ลบทั้งหมดแล้ว', 'All items cleared');
  String itemCount(int n) => _('$n รายการ', n == 1 ? '1 item' : '$n items');

  String get quizTitle => _('ควิซ', 'Quiz');
  String get quizIntro => _('เลือกคำแปลให้ถูก มีทั้งหมด 10 ข้อ',
      'Pick the right Thai meaning for 10 words');
  String get quizFromSaved => _('เฉพาะคำของฉัน', 'My words only');
  String get quizRandom => _('คละกับคำใหม่', 'Mixed with new words');
  String get quizNeedSaved => _(
      'ต้องเก็บคำภาษาอังกฤษไว้อย่างน้อย 4 คำก่อน ถึงจะเล่นแบบนี้ได้',
      'Keep at least 4 English words to use this mode');
  String quizProgress(int i, int n) => _('ข้อ $i จาก $n', 'Question $i of $n');
  String get quizQuestion => _('คำนี้แปลว่าอะไร', 'What does this word mean?');
  String get next => _('ถัดไป', 'Next');
  String get finish => _('ดูผล', 'See result');
  String get correct => _('ถูกต้อง!', 'Correct!');
  String get wrong => _('ยังไม่ถูก', 'Not quite');
  String get quizDone => _('ครบทุกข้อแล้ว!', 'All done!');
  String quizScore(int s, int n) =>
      _('ตอบถูก $s จาก $n ข้อ', 'You got $s out of $n right');
  String get playAgain => _('เล่นอีกครั้ง', 'Play again');
  String get bestScore => _('คะแนนสูงสุด', 'Best score');

  // ---------- games ----------
  String get gamesTitle => _('เกม', 'Games');
  String goalTitle(int n) =>
      _('เป้าหมายวันนี้ ตอบถูก $n คำ', 'Get $n words right today');
  String goalProgress(int done, int goal) => done >= goal
      ? _('ครบเป้าแล้ว วันนี้ตอบถูก $done คำ', 'Done! $done words today')
      : done == 0
          ? _('เล่นเกมไหนก็ได้ มาเริ่มกันเลย', "Any game counts. Let's start")
          : _('เล่นเกมไหนก็ได้ ตอนนี้ได้ $done คำแล้ว',
              'Any game counts. $done so far');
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
      _('จับกลุ่มคำที่ความหมายใกล้กัน', 'Join words that mean the same');
  String get starPrompt =>
      _('แตะคำที่ความหมายใกล้กับ ', 'Tap the words close to ');
  String starRound(int i, int n) => _('กลุ่มที่ $i/$n', 'Group $i/$n');
  String starFind(int n) => _('หาให้ครบ $n คำ', 'Find $n words');
  String get starFindHint =>
      _('ระวังด้วย มีคำตรงข้ามปนอยู่', 'Watch out for opposites');
  String starRight(String w) => _('ใช่เลย $w', 'Yes, $w');
  String starRightHint(String hub, String t, int left) => _(
      'ใกล้กับ $hub ที่แปลว่า $t เหลืออีก $left คำ',
      'Close to $hub ($t). $left to go');
  String starOpposite(String hub, String t) =>
      _('ตรงข้ามกับ $hub ที่แปลว่า $t', 'The opposite of $hub ($t)');
  String starUnrelated(String hub, String t) =>
      _('ไม่เกี่ยวกับ $hub ที่แปลว่า $t', 'Not related to $hub ($t)');
  String starComplete(String w) => _('ครบกลุ่มดาว $w', '$w is complete');
  String starCompleteHint(String words, String t) =>
      _('$words แปลว่า $t ได้เหมือนกัน', '$words can all mean $t');
  String get nextGroup => _('กลุ่มต่อไป', 'Next group');
  String means(String w, String t) => _('$w แปลว่า $t', '$w means $t');
  String isThe(String t, String w) => _('$t คือ $w', '$t is $w');
  String get landedFirst =>
      _('ช้าไปนิดเดียว ไม่เป็นไร', 'It landed first. No problem');
  String get comesBack =>
      _('เดี๋ยวคำนี้จะกลับมาให้ลองใหม่', 'This word comes back in this game');

  String get speakTitle => _('ฝึกพูด', 'Say It');
  String get speakDesc => _('อ่านออกเสียง แล้วดูว่าชัดไหม',
      'Read words aloud and see how clear you are');
  String get hearIt => _('ฟังตัวอย่าง', 'Hear it');
  String get sayIt => _('แตะแล้วอ่านออกเสียง', 'Tap and say it');
  String get listeningNow => _('กำลังฟังอยู่ พูดได้เลย', 'Listening, go ahead');
  String get stopListening => _('หยุดฟัง', 'Stop listening');
  String get skipWord => _('ข้ามคำนี้', 'Skip this word');
  String get sayAgain => _('พูดอีกครั้ง', 'Say it again');
  String get heardNothing => _('ไม่ได้ยินเสียงเลย ลองพูดดังขึ้นอีกนิด',
      'I heard nothing. Try a bit louder.');
  String get noSpeechNetwork => _(
      'ต้องต่อเน็ตก่อน หรือเพิ่มภาษาอังกฤษในการพิมพ์ด้วยเสียงของเครื่อง',
      "Go online, or add English to your phone's voice typing.");
  String get noMicrophone => _(
      'ใช้ไมค์ไม่ได้ ลองเช็กว่าอนุญาตให้แอปใช้ไมค์แล้ว และมือถือเปิดการพิมพ์ด้วยเสียงไว้',
      'No microphone. Allow it for this app, and check that voice typing works on this phone.');
  String clearness(int percent, {required bool good}) => good
      ? _('ชัด $percent%', '$percent% clear')
      : percent >= 50
          ? _('ชัด $percent% อีกนิดเดียว', '$percent% clear, nearly there')
          : _('ชัด $percent% ลองอีกที', '$percent% clear, try again');
  String heardAs(String text) => text.isEmpty
      ? heardNothing
      : _('ได้ยินเป็น "$text"', 'It sounded like "$text"');
  String saidWell(int n, int of) =>
      _('พูดชัด $n จาก $of คำ', 'You said $n of $of words clearly');
  String tip(Slip slip) => switch (slip) {
        Slip.r => _('เสียง r: ม้วนลิ้นขึ้น แต่อย่าให้แตะเพดานปาก',
            'For r, curl your tongue up without touching the roof of your mouth.'),
        Slip.l => _('เสียง l: แตะปลายลิ้นไว้หลังฟันบน',
            'For l, keep the tip of your tongue behind your top teeth.'),
        Slip.v => _('เสียง v: ฟันบนแตะริมฝีปากล่าง แล้วเปล่งเสียงให้สั่น',
            'For v, touch your lower lip with your top teeth and hum.'),
        Slip.th => _('เสียง th: แลบปลายลิ้นไว้ระหว่างฟัน แล้วเป่าลม',
            'For th, put the tip of your tongue between your teeth and blow.'),
        Slip.sh => _('เสียง sh: ห่อปากแล้วเป่าลมยาว ๆ อย่ากักลม',
            'For sh, round your lips and let the air flow without a stop.'),
        Slip.ch => _('เสียง ch: กักลมไว้ก่อน แล้วปล่อยออกสั้น ๆ',
            'For ch, hold the air for a moment, then let it go.'),
        Slip.ending => _('ออกเสียงตัวสะกดท้ายคำให้ครบ',
            'Say the last sound of the word too.'),
      };

  String get fillTitle => _('เติมคำในประโยค', 'Fill the Gap');
  String get fillDesc => _('เลือกคำที่หายไปจากประโยค', 'Pick the missing word');
  String get fillPrompt => _('คำไหนหายไป', 'Which word is missing?');
  String get fillBlank => _('ช่องว่าง', 'blank');
  String get fillAskHint =>
      _('ขอคำใบ้ (จะได้แค่ 5 คะแนน)', 'Show a hint (only 5 points)');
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
  String get listenSlow => _('ฟังช้า ๆ', 'Slower');
  String get check => _('ตรวจ', 'Check');
  String youTyped(String w) => _('คุณพิมพ์ $w', 'You typed $w');
  String get noVoice => _(
      'ถ้าไม่ได้ยินเสียง ลองเพิ่มเสียงอ่านภาษาอังกฤษในการตั้งค่าของเครื่อง',
      "Can't hear it? Install an English voice in your phone's settings");
  String get noMistakes => _('ไม่พลาดเลยสักคำ', 'No mistakes at all');
  String get xpLabel => _('XP ทั้งหมด', 'Total XP');
  String get statStreak => _('วันติดต่อกัน', 'Day streak');
  String get statKept => _('คำที่เก็บไว้', 'Words kept');
  String levelLabel(int n) => _('เลเวล $n', 'Level $n');
  String xpToNext(int n) =>
      _('อีก $n XP จะขึ้นเลเวลถัดไป', '$n XP to next level');
  String streakDays(int n) =>
      _('$n วันติดต่อกัน', n == 1 ? '1-day streak' : '$n-day streak');
  String get play => _('เล่น', 'Play');
  String bestLabel(int n) => _('สูงสุด $n', 'Best $n');
  String get rainTitle => _('ฝนคำศัพท์', 'Word Rain');
  String get rainDesc =>
      _('แตะคำแปลให้ทันก่อนตกถึงพื้น', 'Tap the right meaning before it lands');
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
  String get paused => _('พักเกม', 'Paused');
  String get resume => _('เล่นต่อ', 'Resume');
  String get hint => _('ใบ้', 'Hint');
  String get skip => _('ข้าม', 'Skip');
  String get shuffle => _('สลับ', 'Shuffle');
  String get spellPrompt =>
      _('สะกดคำภาษาอังกฤษที่แปลว่า', 'Spell the English word for');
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
  String get speechRate => _('ความเร็วเสียงอ่าน', 'Speaking speed');
  String get testVoice => _('ลองฟังเสียง', 'Test voice');
  String get data => _('ข้อมูล', 'Data');
  String get saveHistory => _('บันทึกประวัติการค้นหา', 'Keep search history');
  String get remindTitle => _('เตือนให้ทบทวน', 'Remind me to review');
  String get remindSub => _('วันละครั้ง เฉพาะวันที่มีคำต้องทบทวน',
      'Once a day, only when words are due');
  String get remindTime => _('เวลาเตือน', 'Time');
  String get ok => _('ตกลง', 'OK');
  String get hour => _('ชั่วโมง', 'Hour');
  String get minute => _('นาที', 'Minute');
  String get remindOffer =>
      _('ให้แอปเตือนเมื่อถึงเวลาทบทวนไหม', 'Remind you when words are due?');
  String get turnOn => _('เปิดเตือน', 'Turn on');
  String remindOn(String time) =>
      _('จะเตือนประมาณ $time', 'You will be reminded around $time');
  String get remindBlocked => _('เครื่องนี้ปิดการแจ้งเตือนของแอปไว้',
      'Notifications from this app are off on this phone');
  String get openSettings => _('ตั้งค่า', 'Settings');

  String get backUp => _('สำรองคำของฉัน', 'Back up my words');
  String get backUpSub => _('ส่งเป็นข้อความ รวมรอบทบทวนและ XP ด้วย',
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
      _('เอาคำที่สำรองไว้กลับมา', 'Bring back a text you kept');
  String get restoreHow => _(
      'คัดลอกข้อความที่สำรองไว้มาทั้งหมด แล้วกด "วางและกู้คืน" คำที่มีอยู่ตอนนี้จะไม่หาย',
      'Copy the whole backup text first, then paste it here. '
          'The words you already have stay.');
  String get pasteRestore => _('วางและกู้คืน', 'Paste and restore');
  String get noBackup => _('ไม่เจอข้อความที่สำรองไว้ หรืออาจคัดลอกมาไม่ครบ',
      'No backup found, or it was not copied completely');
  String restored(int n) => n == 0
      ? _('กู้คืนแล้ว ไม่มีคำเพิ่ม', 'Restored. No new words')
      : _('กู้คืนแล้ว เพิ่ม $n คำ',
          n == 1 ? 'Restored 1 word' : 'Restored $n words');
  String get resetData => _('ล้างข้อมูลทั้งหมด', 'Reset all data');
  String get resetDataSub => _(
      'ลบคำที่เก็บไว้ ประวัติ การตั้งค่า และรูปโปรไฟล์',
      'Removes kept words, history, settings and your profile picture');
  String get resetQ => _('ล้างข้อมูลทั้งหมดเลยไหม', 'Reset all app data?');
  // ---------- new versions of the app ----------
  String updateFound(String v) => _('มีเวอร์ชันใหม่ $v', 'Version $v is out');
  String updateSize(int bytes) {
    final mb = (bytes / (1 << 20)).ceil();
    return _('ขนาด $mb MB อัปเดตแล้วคำที่เก็บไว้ยังอยู่ครบ',
        '$mb MB. Your kept words stay as they are');
  }

  String get update => _('อัปเดต', 'Update');
  String updateLoading(int percent) =>
      _('กำลังโหลด $percent%', 'Downloading $percent%');
  String get stop => _('หยุด', 'Stop');
  String get tryAgain => _('ลองอีกครั้ง', 'Try again');
  String get notNow => _('ไว้ก่อน', 'Not now');
  String get updateInstalling => _(
      'กำลังติดตั้ง เดี๋ยวแอปจะปิดเอง แล้วเปิดใหม่ได้เลย',
      'Installing. The app closes by itself, then open it again');
  String get updateNotAllowed => _(
      'ครั้งแรกต้องอนุญาตให้แอปนี้ติดตั้งแอปก่อน แตะตั้งค่าแล้วเปิดสวิตช์ '
          'ถ้าแอปปิดไป ให้เปิดใหม่ แล้วจะอัปเดตต่อเอง',
      'The first time, you need to allow this app to install apps. Turn on '
          'the switch in the settings. If the app closes, open it again and '
          'the update goes on by itself');
  String get updateOtherKey => _(
      'เวอร์ชันใหม่ลงทับเวอร์ชันนี้ไม่ได้ ให้สำรองคำในหน้าฉันก่อน '
          'แล้วลบแอปนี้และลงใหม่จากหน้าดาวน์โหลด',
      'The new version cannot go over this one. Back up your words on the Me '
          'page, then remove the app and install it again from the download '
          'page');
  String get updatePage => _('เปิดหน้าดาวน์โหลด', 'Open the download page');
  String get updateNoDownload => _('โหลดไม่สำเร็จ ลองเช็กเน็ตแล้วโหลดใหม่',
      'The download failed. Check your connection and try again');
  String get updateCancelled => _(
      'การติดตั้งถูกยกเลิก ลองอีกครั้ง แล้วแตะอัปเดตเมื่อ Android ถาม',
      'The installation was cancelled. Try again, and tap Update when '
          'Android asks');
  String get updateNoInstall => _(
      'ติดตั้งไม่สำเร็จ ลองโหลดมาลงเองจากหน้าดาวน์โหลด',
      'Android could not install it. Try it from the download page');
  String get updateCheck => _('เช็กเวอร์ชันใหม่', 'Check for a new version');
  String get updateNone => _('ใช้เวอร์ชันล่าสุดอยู่แล้ว', 'This is the latest');
  String get updateNoAnswer => _('ตอนนี้เช็กไม่ได้ ลองใหม่ตอนมีเน็ต',
      'Could not check. Try again when online');
  String get updateAuto =>
      _('เช็กให้ทุกครั้งที่เปิดแอป', 'Check when the app opens');
  String get updateAutoSub => _('ใช้เน็ตแค่ตอนเช็กและโหลดจาก GitHub',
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
