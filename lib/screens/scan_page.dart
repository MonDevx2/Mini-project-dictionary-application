import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_state.dart';
import '../core/scan.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/dictionary_db.dart';
import '../data/models.dart';
import '../data/word_lists.dart';
import '../widgets/common.dart';

/// Asks for a picture and opens it with its words ready to tap.
Future<void> openScan(BuildContext context) async {
  final path = await _pickPicture(context);
  if (path == null || !context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => ScanPage(path)));
}

/// Android may close the app while its camera is open. This picks up the
/// picture that was taken meanwhile.
Future<void> resumeScan(BuildContext context) async {
  try {
    final lost = await ImagePicker().retrieveLostData();
    if (lost.file case final file? when context.mounted) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => ScanPage(file.path)));
    }
  } catch (_) {
    // Only Android has this.
  }
}

Future<String?> _pickPicture(BuildContext context) async {
  final s = S.of(context);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (source, icon, label) in [
          (ImageSource.camera, Icons.photo_camera_outlined, s.takePicture),
          (ImageSource.gallery, Icons.photo_library_outlined, s.choosePicture),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () => Navigator.pop(context, source),
          ),
        const SizedBox(height: 12),
      ]),
    ),
  );
  if (source == null) return null;
  try {
    final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2400,
        maxHeight: 2400,
        requestFullMetadata: false);
    return file?.path;
  } on PlatformException catch (e) {
    debugPrint('Picture error: $e');
    if (context.mounted) showToast(context, s.noPicture);
    return null;
  }
}

/// A picture of which each word can be tapped, over the words in it that are
/// worth knowing.
class ScanPage extends StatefulWidget {
  const ScanPage(this.path, {super.key});

  /// Of a copy that belongs to the app; it is deleted once it was read.
  final String path;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  ui.Image? _picture;
  List<ScannedWord>? _words;

  /// By the word as it is written in the picture.
  Map<String, WordHit> _entries = const {};
  List<WordHit> _worthKnowing = const [];
  ScannedWord? _picked;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _read(widget.path);
  }

  @override
  void dispose() {
    _picture?.dispose();
    super.dispose();
  }

  Future<void> _read(String path) async {
    try {
      final codec = await ui.instantiateImageCodecFromBuffer(
          await ui.ImmutableBuffer.fromFilePath(path));
      final picture = (await codec.getNextFrame()).image;
      codec.dispose();
      if (!mounted) return picture.dispose();
      setState(() => _picture = picture);
      final words = await readWords(path);
      final entries =
          await DictionaryDb.instance.headwordsOf(words.map((w) => w.text));
      final lists = await WordLists.load();
      if (!mounted) return;
      setState(() {
        _words = words;
        _entries = entries;
        _worthKnowing = lists.worthKnowing(entries.values,
            level: AppScope.read(context).gameLevel);
      });
    } catch (e) {
      debugPrint('Scan error: $e');
      if (mounted) setState(() => _failed = true);
    } finally {
      File(path).delete().ignore();
    }
  }

  Future<void> _another() async {
    final path = await _pickPicture(context);
    if (path == null || !mounted) return;
    setState(() {
      _picture?.dispose();
      _picture = null;
      _words = _picked = null;
      _entries = const {};
      _worthKnowing = const [];
      _failed = false;
    });
    await _read(path);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final picture = _picture;
    return Scaffold(
      appBar: AppBar(title: Text(s.scanTitle), actions: [
        IconButton(
          tooltip: s.anotherPicture,
          icon: const Icon(Icons.add_a_photo_outlined),
          onPressed: _words == null && !_failed ? null : _another,
        ),
        const SizedBox(width: 8),
      ]),
      body: _failed
          ? EmptyState(
              icon: Icons.broken_image_outlined,
              title: s.scanFailed,
              subtitle: s.scanTip)
          : picture == null
              ? const Center(child: CircularProgressIndicator())
              : OrientationBuilder(
                  builder: (context, orientation) => Flex(
                    direction: orientation == Orientation.portrait
                        ? Axis.vertical
                        : Axis.horizontal,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: _view(picture)),
                      Expanded(flex: 4, child: SafeArea(child: _below(s))),
                    ],
                  ),
                ),
    );
  }

  Widget _view(ui.Image picture) => ColoredBox(
        color: Colors.black,
        child: InteractiveViewer(
          maxScale: 8,
          child: Center(
            child: AspectRatio(
              aspectRatio: picture.width / picture.height,
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  onTapUp: (tap) {
                    final word = wordAt(
                        _words ?? const [], tap.localPosition, box.biggest);
                    if (word == null) return;
                    HapticFeedback.selectionClick();
                    setState(() => _picked = word);
                  },
                  child: CustomPaint(
                    foregroundPainter: _MarksPainter([
                      for (final w in _words ?? const <ScannedWord>[])
                        if (_worthKnowing.contains(_entries[w.text])) w.box
                    ], _picked?.box),
                    child: RawImage(image: picture, fit: BoxFit.fill),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _below(S s) {
    final words = _words;
    if (words == null) return const Center(child: CircularProgressIndicator());
    if (words.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
              icon: Icons.document_scanner_outlined,
              title: s.noWordsInPicture,
              subtitle: s.scanTip),
        ),
      );
    }
    final picked = _picked;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (picked == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(s.tapAWord),
          )
        else if (_entries[picked.text] case final hit?)
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: _WordRow(hit, big: true),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(s.notInDictionary(picked.text)),
          ),
        if (_worthKnowing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(s.worthKnowing(_worthKnowing.length),
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        for (final hit in _worthKnowing) _WordRow(hit),
      ],
    );
  }
}

/// A word with its meaning, a voice and a button to keep it.
class _WordRow extends StatelessWidget {
  const _WordRow(this.hit, {this.big = false});
  final WordHit hit;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final kept = app.isFavorite(hit.word);
    return ListTile(
      contentPadding: EdgeInsets.fromLTRB(big ? 16 : 4, 0, big ? 8 : 0, 0),
      title: Text(hit.word,
          style: TextStyle(
              fontSize: big ? 24 : 17,
              fontWeight: big ? FontWeight.w800 : FontWeight.w700)),
      subtitle: Text(hit.preview,
          maxLines: big ? 2 : 1, overflow: TextOverflow.ellipsis),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        SpeakButton(hit.word, tooltip: s.listen),
        IconButton(
          tooltip: kept ? s.kept : s.keep,
          isSelected: kept,
          selectedIcon: const Icon(Icons.star_rounded, color: Night.star),
          icon: const Icon(Icons.star_outline_rounded),
          onPressed: () => app.toggleFavorite(hit.word),
        ),
      ]),
      onTap: () => openWord(context, hit.word),
    );
  }
}

/// Marks words as with a yellow pen, and frames the one that was tapped.
class _MarksPainter extends CustomPainter {
  _MarksPainter(this.marked, this.picked);
  final List<Rect> marked;
  final Rect? picked;

  @override
  void paint(Canvas canvas, Size size) {
    RRect on(Rect r, double grow) => RRect.fromRectAndRadius(
        Rect.fromLTRB(r.left * size.width, r.top * size.height,
                r.right * size.width, r.bottom * size.height)
            .inflate(grow),
        const Radius.circular(3));
    final pen = Paint()
      ..color = Night.star
      ..blendMode = BlendMode.multiply;
    for (final r in marked) {
      canvas.drawRRect(on(r, 1), pen);
    }
    if (picked case final r?) {
      canvas
        ..drawRRect(
            on(r, 3),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..color = Colors.white)
        ..drawRRect(
            on(r, 3),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = const Color(0xFF2B2F8A));
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.picked != picked || old.marked.length != marked.length;
}
