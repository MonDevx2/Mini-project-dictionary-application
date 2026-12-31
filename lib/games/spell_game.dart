import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/tts.dart';
import '../data/word_lists.dart';
import 'game_art.dart';
import 'game_fx.dart';
import 'game_over_sheet.dart';
import 'game_sky.dart';
import 'game_ui.dart';
import 'word_pool.dart';

class _Tile {
  _Tile(this.id, this.letter);
  final int id;
  final String letter;
  int? slot; // index of the slot it sits in, or null when in the tray
}

class _Flight {
  _Flight(this.tile, this.from, this.to, this.toSlot);
  final _Tile tile;
  final Offset from;
  final Offset to;
  final int? toSlot; // null = flying back to the tray
}

enum _Phase { loading, countdown, playing, over }

/// Time-attack spelling game: unscramble the English word for a Thai meaning.
class SpellGame extends StatefulWidget {
  const SpellGame({super.key});
  static const id = 'spell';

  @override
  State<SpellGame> createState() => _SpellGameState();
}

class _SpellGameState extends State<SpellGame> {
  static const _duration = 60;

  final _rnd = Random();
  final _stackKey = GlobalKey();
  final _fieldKey = GlobalKey<ParticleFieldState>();
  final _shakeKey = GlobalKey<ShakerState>();
  final _slotKeys = <GlobalKey>[];
  final _tileKeys = <int, GlobalKey>{};

  late WordPool _pool;
  _Phase _phase = _Phase.loading;
  GameWord? _target;
  List<_Tile> _tiles = [];
  List<_Tile?> _slots = [];
  final _flights = <_Flight>[];
  final _missed = <(String, String)>[];
  bool? _result; // true = correct, false = wrong, null = pending
  Timer? _timer;
  double _timeLeft = _duration.toDouble();
  int _score = 0;
  int _solved = 0;
  int _streak = 0;
  int _xp = 0;
  bool _isBest = false;
  bool _usedHint = false;
  bool _showing = false; // the answer to a skipped word
  double _tileSize = 52; // smaller for long words, so they fit in one row

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    Tts.instance.stop();
    super.dispose();
  }

  Future<void> _start() async {
    _timer?.cancel();
    setState(() {
      _phase = _Phase.loading;
      _score = 0;
      _solved = 0;
      _streak = 0;
      _timeLeft = _duration.toDouble();
      _missed.clear();
    });
    _pool =
        await WordPool.load(AppScope.read(context), maxLen: 7, maxMeaning: 30);
    if (!mounted) return;
    _nextWord();
    setState(() => _phase = _Phase.countdown);
  }

  void _begin() {
    setState(() => _phase = _Phase.playing);
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      // Time stands still while a tapped reminder shows its review on top.
      if (!mounted || !(ModalRoute.isCurrentOf(context) ?? true)) return;
      setState(() => _timeLeft -= 0.1);
      if (_timeLeft <= 0) {
        t.cancel();
        _gameOver();
      }
    });
  }

  void _nextWord() {
    final w = _pool.next();
    final letters = w.word.toLowerCase().split('');
    var order = List.generate(letters.length, (i) => i);
    for (var i = 0; i < 10; i++) {
      order.shuffle(_rnd);
      if (order.map((i) => letters[i]).join() != letters.join()) break;
    }
    setState(() {
      _target = w;
      _result = null;
      _usedHint = false;
      _showing = false;
      _flights.clear();
      _tiles = [for (final (n, i) in order.indexed) _Tile(n, letters[i])];
      _slots = List.filled(letters.length, null);
      _slotKeys
        ..clear()
        ..addAll(List.generate(letters.length, (_) => GlobalKey()));
      _tileKeys
        ..clear()
        ..addAll({for (final t in _tiles) t.id: GlobalKey()});
    });
  }

  Offset? _posOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || stack == null) return null;
    return box.localToGlobal(Offset.zero, ancestor: stack);
  }

  void _tapTile(_Tile t) {
    if (_phase != _Phase.playing || _result != null || t.slot != null) return;
    if (_flights.any((f) => f.tile == t)) return;
    final slot = _slots.indexWhere((s) => s == null);
    if (slot < 0) return;
    HapticFeedback.selectionClick();
    final from = _posOf(_tileKeys[t.id]!);
    final to = _posOf(_slotKeys[slot]);
    _slots[slot] = t;
    t.slot = slot;
    if (from != null && to != null) {
      setState(() => _flights.add(_Flight(t, from, to, slot)));
    } else {
      setState(() {});
      _checkFull();
    }
  }

  void _tapSlot(int i) {
    final t = _slots[i];
    if (_phase != _Phase.playing || _result != null || t == null) return;
    if (_flights.any((f) => f.tile == t)) return;
    HapticFeedback.selectionClick();
    final from = _posOf(_slotKeys[i]);
    final to = _posOf(_tileKeys[t.id]!);
    _slots[i] = null;
    t.slot = null;
    if (from != null && to != null) {
      setState(() => _flights.add(_Flight(t, from, to, null)));
    } else {
      setState(() {});
    }
  }

  void _landed(_Flight f) {
    setState(() => _flights.remove(f));
    if (f.toSlot != null) _checkFull();
  }

  void _checkFull() {
    if (_slots.any((s) => s == null) || _flights.isNotEmpty) return;
    final guess = _slots.map((t) => t!.letter).join();
    final target = _target!;
    if (guess == target.word.toLowerCase()) {
      HapticFeedback.lightImpact();
      // With a hint the word was not really recalled.
      AppScope.read(context).practised(target.word, produced: !_usedHint);
      _solved++;
      _streak++;
      final pts = target.word.length * 10 + _streak * 5 - (_usedHint ? 15 : 0);
      _score += max(pts, 5);
      _timeLeft = min(_duration.toDouble(), _timeLeft + 3);
      setState(() => _result = true);
      final mid = _posOf(_slotKeys[_slotKeys.length ~/ 2]);
      if (mid != null) {
        _fieldKey.currentState?.burst(mid + Offset(_tileSize / 2, 0),
            count: 44, confetti: true, speed: 420, ring: true);
      }
      Tts.instance.speak(target.word, rate: AppScope.read(context).speechRate);
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted && _phase == _Phase.playing) _nextWord();
      });
    } else {
      HapticFeedback.heavyImpact();
      _streak = 0;
      setState(() => _result = false);
      _shakeKey.currentState?.shake();
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted || _phase != _Phase.playing) return;
        setState(() {
          for (final t in _tiles) {
            t.slot = null;
          }
          _slots = List.filled(_slots.length, null);
          _result = null;
        });
      });
    }
  }

  void _hint() {
    if (_phase != _Phase.playing || _result != null || _flights.isNotEmpty) {
      return;
    }
    final word = _target!.word.toLowerCase();
    // Clear the first wrong slot, then place the right letter there.
    for (var i = 0; i < _slots.length; i++) {
      final t = _slots[i];
      if (t != null && t.letter == word[i]) continue;
      if (t != null) {
        t.slot = null;
        _slots[i] = null;
      }
      final tile = _tiles.firstWhere(
          (x) => x.slot == null && x.letter == word[i],
          orElse: () => _tiles.firstWhere(
              (x) => x.letter == word[i] && x.slot != null && x.slot! > i));
      if (tile.slot != null) _slots[tile.slot!] = null;
      tile.slot = i;
      _slots[i] = tile;
      _usedHint = true;
      setState(() {});
      _checkFull();
      return;
    }
  }

  void _skip() {
    if (_phase != _Phase.playing || _result != null) return;
    final t = _target!;
    _keep(t);
    _streak = 0;
    // Show the answer before moving on.
    final letters = t.word.toLowerCase().split('');
    final rest = [..._tiles];
    setState(() {
      _flights.clear();
      _showing = true;
      _result = true;
      for (final (i, l) in letters.indexed) {
        final tile = rest.firstWhere((x) => x.letter == l);
        rest.remove(tile);
        tile.slot = i;
        _slots[i] = tile;
      }
    });
    Tts.instance.speak(t.word, rate: AppScope.read(context).speechRate);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted && _phase == _Phase.playing) _nextWord();
    });
  }

  void _keep(GameWord w) {
    AppScope.read(context).missed(w.word);
    if (!_missed.any((m) => m.$1 == w.word)) _missed.add((w.word, w.meaning));
  }

  void _shuffleTray() {
    if (_result != null) return;
    setState(() => _tiles.shuffle(_rnd));
  }

  void _gameOver() {
    final t = _target;
    if (t != null && _result != true) _keep(t);
    _xp = (_score / 3).round() + _solved * 3;
    _isBest =
        AppScope.read(context).finishGame(SpellGame.id, _score, xpEarned: _xp);
    setState(() => _phase = _Phase.over);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return GameScaffold(
      look: GameLook.spell,
      scenery: Scenery.planet,
      child: Stack(children: [
        SafeArea(
          child: Stack(key: _stackKey, children: [
            Column(children: [
              _topBar(context, s),
              Expanded(child: _board(context, s)),
            ]),
            for (final f in _flights) _flightWidget(f),
            ParticleField(key: _fieldKey),
            if (_phase == _Phase.loading)
              const Center(
                  child: CircularProgressIndicator(color: Colors.white)),
            if (_phase == _Phase.countdown) Countdown(onDone: _begin),
          ]),
        ),
        if (_phase == _Phase.over)
          GameOverCard(
            title: s.timeUp,
            subtitle: s.wordsSolved(_solved),
            score: _score,
            best: AppScope.read(context).bestScore(SpellGame.id),
            isBest: _isBest,
            xp: _xp,
            review: _missed,
            onReplay: _start,
            onExit: () => Navigator.pop(context),
          ),
      ]),
    );
  }

  Widget _topBar(BuildContext context, S s) {
    final frac = (_timeLeft / _duration).clamp(0.0, 1.0);
    final hurry = _timeLeft < 10;
    return GameBar(
      middle: Row(children: [
        SizedBox(
          width: 30,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text('${max(0, _timeLeft.ceil())}',
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: hurry ? Night.coral : Colors.white)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GameProgress(frac,
              smooth: false, color: hurry ? Night.coral : Night.star),
        ),
      ]),
      score: _score,
    );
  }

  Widget _board(BuildContext context, S s) {
    final t = _target;
    if (t == null) return const SizedBox.shrink();
    final slotColor = switch (_result) {
      true => _showing ? Night.soft : Night.star,
      false => Night.coral,
      null => Colors.white,
    };
    return LayoutBuilder(builder: (context, box) {
      final n = _slots.length;
      _tileSize = min(52, (box.maxWidth - 40 - 8 * (n - 1)) / n);
      return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - 40),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                transitionBuilder: (child, a) => SlideTransition(
                  position: Tween(begin: const Offset(0.3, 0), end: Offset.zero)
                      .animate(CurvedAnimation(
                          parent: a, curve: Curves.easeOutCubic)),
                  child: FadeTransition(opacity: a, child: child),
                ),
                child: Container(
                  key: ValueKey(t.word),
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
                  decoration: glass(edge: GameLook.spell.accent),
                  child: Column(children: [
                    Text(s.spellPrompt,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Night.soft)),
                    const SizedBox(height: 6),
                    Text(t.meaning,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 32,
                            height: 1.35,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    GlassPill(
                      color: GameLook.spell.accent,
                      height: 30,
                      child: Text(s.letters(t.word.length),
                          style: const TextStyle(fontSize: 14)),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 32),
              Shaker(
                key: _shakeKey,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < _slots.length; i++)
                      GestureDetector(
                        key: _slotKeys[i],
                        onTap: () => _tapSlot(i),
                        child: _slotBox(i, slotColor),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 36),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 10,
                children: [
                  for (final tile in _tiles)
                    SizedBox(
                      key: _tileKeys[tile.id],
                      width: _tileSize,
                      height: _tileSize,
                      child: AnimatedScale(
                        scale: tile.slot == null &&
                                !_flights.any(
                                    (f) => f.tile == tile && f.toSlot == null)
                            ? 1
                            : 0,
                        duration: const Duration(milliseconds: 180),
                        child: Pressable(
                          onTap: () => _tapTile(tile),
                          child: _LetterTile(tile.letter),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 36),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _RoundAction(
                    icon: Icons.lightbulb_rounded,
                    label: s.hint,
                    color: Night.star,
                    onTap: _hint),
                _RoundAction(
                    icon: Icons.shuffle_rounded,
                    label: s.shuffle,
                    color: const Color(0xFFC3B4FF),
                    onTap: _shuffleTray),
                _RoundAction(
                    icon: Icons.volume_up_rounded,
                    label: s.listen,
                    color: const Color(0xFF8CEBD2),
                    onTap: () => Tts.instance.speak(t.word,
                        rate: AppScope.read(context).speechRate)),
                _RoundAction(
                    icon: Icons.skip_next_rounded,
                    label: s.skip,
                    color: const Color(0xFFFFC093),
                    onTap: _skip),
              ]),
            ]),
          ));
    });
  }

  Widget _slotBox(int i, Color resultColor) {
    final tile = _slots[i];
    final flying = tile != null && _flights.any((f) => f.tile == tile);
    final show = tile != null && !flying;
    final next = _result == null && i == _slots.indexWhere((s) => s == null);
    final won = _result == true && !_showing;
    return AnimatedContainer(
      duration: Duration(milliseconds: 200 + i * 60),
      curve: Curves.easeOutBack,
      width: _tileSize,
      height: _tileSize + 6,
      transform: Matrix4.translationValues(0, _result == true ? -10 : 0, 0),
      padding: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: show ? Colors.transparent : const Color(0xA60B0D2C),
        border: Border.all(
            color: show
                ? Colors.transparent
                : next
                    ? GameLook.spell.accent
                    : Colors.white.withValues(alpha: 0.2),
            width: 2),
        boxShadow: [
          if (won)
            BoxShadow(
                color: Night.star.withValues(alpha: 0.55), blurRadius: 22),
        ],
      ),
      child: show
          ? OverflowBox(
              maxWidth: _tileSize,
              maxHeight: _tileSize,
              child: SizedBox.square(
                dimension: _tileSize,
                child: _LetterTile(tile.letter,
                    color: _result == null ? _LetterTile.plain : resultColor),
              ),
            )
          : null,
    );
  }

  Widget _flightWidget(_Flight f) {
    return TweenAnimationBuilder<double>(
      key: ObjectKey(f),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      onEnd: () => _landed(f),
      builder: (context, v, child) {
        final p = Offset.lerp(f.from, f.to, v)!;
        final arc = -sin(v * pi) * 40;
        return Positioned(
          left: p.dx,
          top: p.dy + arc,
          child: Transform.rotate(angle: sin(v * pi) * 0.2, child: child),
        );
      },
      child: SizedBox(
          width: _tileSize,
          height: _tileSize,
          child: _LetterTile(f.tile.letter)),
    );
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile(this.letter, {this.color = plain});
  final String letter;
  final Color color;

  static const plain = Color(0xFFE6DFFF);

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: raised(color),
      child: Text(letter.toUpperCase(),
          style: const TextStyle(
              fontSize: 25, fontWeight: FontWeight.w800, color: Night.ink)),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Pressable(
        onTap: onTap,
        child: Column(children: [
          Container(
            width: 54,
            height: 54,
            decoration: raised(color, radius: 27),
            child: Icon(icon, size: 26, color: Night.ink),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: 72,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  style: const TextStyle(color: Night.soft, fontSize: 13)),
            ),
          ),
        ]),
      ),
    );
  }
}
