import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/profile_picture.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/pick_picture.dart';

/// Asks for a new profile picture, or whether to remove the one there is.
Future<void> changeProfilePicture(BuildContext context) async {
  final app = AppScope.read(context);
  final picture = ProfilePicture.instance;
  // Android may close the app while its camera is open.
  app.choosingProfile = true;
  final path = await pickPicture(context,
      onRemove: picture.value == null ? null : picture.remove);
  app.choosingProfile = false;
  if (path == null || !context.mounted) return;
  await openCrop(context, path);
}

Future<void> openCrop(BuildContext context, String path) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => CropPage(path)));

/// Moves and enlarges a picture under a round window, and keeps what is in
/// there as the profile picture.
class CropPage extends StatefulWidget {
  const CropPage(this.path, {super.key});

  /// Of a copy that belongs to the app; it is deleted once it was read.
  final String path;

  @override
  State<CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<CropPage> {
  ui.Image? _picture;
  bool _failed = false;
  bool _saving = false;

  /// The width and height of the window.
  double _side = 0;
  var _view = TransformationController();

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _picture?.dispose();
    _view.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    try {
      final codec = await ui.instantiateImageCodecFromBuffer(
          await ui.ImmutableBuffer.fromFilePath(widget.path));
      final picture = (await codec.getNextFrame()).image;
      codec.dispose();
      if (!mounted) return picture.dispose();
      setState(() => _picture = picture);
    } catch (e) {
      debugPrint('Picture error: $e');
      if (mounted) setState(() => _failed = true);
    } finally {
      File(widget.path).delete().ignore();
    }
  }

  /// How much the picture is enlarged to just fill the window.
  double _scale(ui.Image picture) => _side / min(picture.width, picture.height);

  /// Shows the middle of the picture in a window of this [side].
  void _center(ui.Image picture, double side) {
    if (_side == side) return;
    _side = side;
    final scale = _scale(picture);
    final before = _view;
    WidgetsBinding.instance.addPostFrameCallback((_) => before.dispose());
    _view = TransformationController(Matrix4.translationValues(
        (side - picture.width * scale) / 2,
        (side - picture.height * scale) / 2,
        0));
  }

  Future<void> _save() async {
    final picture = _picture!;
    setState(() => _saving = true);
    final scale = _scale(picture);
    const size = ProfilePicture.size;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
        picture,
        Rect.fromPoints(_view.toScene(Offset.zero) / scale,
            _view.toScene(Offset(_side, _side)) / scale),
        Offset.zero & const Size.square(size + 0.0),
        Paint()..filterQuality = FilterQuality.medium);
    final drawn = recorder.endRecording();
    final small = await drawn.toImage(size, size);
    drawn.dispose();
    final png = await small.toByteData(format: ui.ImageByteFormat.png);
    small.dispose();
    final saved = png != null &&
        await ProfilePicture.instance.save(png.buffer.asUint8List());
    if (!mounted) return;
    if (saved) return Navigator.pop(context);
    setState(() => _saving = false);
    showToast(context, S.of(context).pictureNotSaved);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final picture = _picture;
    return Scaffold(
      appBar: AppBar(title: Text(s.profilePicture)),
      body: _failed
          ? Center(
              child: SingleChildScrollView(
                child: EmptyState(
                    icon: Icons.broken_image_outlined,
                    title: s.pictureUnreadable,
                    subtitle: s.pictureUnreadableHint),
              ),
            )
          : picture == null
              ? const Center(child: CircularProgressIndicator())
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: LayoutBuilder(
                        builder: (context, box) => _editor(s, picture, box)),
                  ),
                ),
    );
  }

  Widget _editor(S s, ui.Image picture, BoxConstraints box) {
    final upright = box.maxHeight > box.maxWidth;
    _center(
        picture,
        (upright
                ? min(box.maxWidth, box.maxHeight - 150)
                : min(box.maxHeight, box.maxWidth - 260))
            .clamp(60, 440));
    final hint = Text(s.cropHint,
        textAlign: TextAlign.center,
        style:
            TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant));
    final button = FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
      onPressed: _saving ? null : _save,
      child: Text(s.useThisPicture),
    );
    return upright
        ? Column(children: [
            Expanded(child: Center(child: _window(picture))),
            const SizedBox(height: 12),
            hint,
            const SizedBox(height: 16),
            button,
          ])
        : Row(children: [
            Expanded(child: Center(child: _window(picture))),
            const SizedBox(width: 20),
            SizedBox(
              width: 220,
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [hint, const SizedBox(height: 16), button]),
                ),
              ),
            ),
          ]);
  }

  Widget _window(ui.Image picture) {
    final scale = _scale(picture);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox.square(
        dimension: _side,
        child: Stack(children: [
          InteractiveViewer(
            transformationController: _view,
            constrained: false,
            minScale: 1,
            maxScale: 6,
            child: RawImage(
              image: picture,
              width: picture.width * scale,
              height: picture.height * scale,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
            ),
          ),
          const Positioned.fill(
              child:
                  IgnorePointer(child: CustomPaint(painter: _RoundWindow()))),
        ]),
      ),
    );
  }
}

/// Dims what will not be seen in the round picture.
class _RoundWindow extends CustomPainter {
  const _RoundWindow();

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas
      ..drawPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(all)
            ..addOval(all.deflate(2)),
          Paint()..color = Night.ink.withValues(alpha: 0.62))
      ..drawOval(
          all.deflate(2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RoundWindow old) => false;
}
