import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/strings.dart';
import 'common.dart';

/// Asks for a picture from the camera or the phone, and answers with the path
/// of a copy that belongs to the app. [onRemove] adds a way to go without.
Future<String?> pickPicture(BuildContext context,
    {VoidCallback? onRemove}) async {
  final s = S.of(context);
  final scheme = Theme.of(context).colorScheme;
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
        if (onRemove != null)
          ListTile(
            leading: Icon(Icons.delete_outline_rounded, color: scheme.error),
            title: Text(s.removePicture, style: TextStyle(color: scheme.error)),
            onTap: () {
              Navigator.pop(context);
              onRemove();
            },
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
