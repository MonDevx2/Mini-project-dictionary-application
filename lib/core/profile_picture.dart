import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

/// The person's own picture. It stays on the phone, as a file next to the
/// dictionary.
class ProfilePicture extends ValueNotifier<Uint8List?> {
  ProfilePicture._() : super(null);
  static final ProfilePicture instance = ProfilePicture._();

  /// The width and height it is kept in.
  static const size = 512;

  Future<File> get _file async =>
      File(p.join(await getDatabasesPath(), 'profile.png'));

  Future<void> load() async {
    try {
      final file = await _file;
      value = await file.exists() ? await file.readAsBytes() : null;
    } catch (e) {
      debugPrint('Profile picture error: $e');
    }
  }

  /// Keeps [png]; false if there is no room for it.
  Future<bool> save(Uint8List png) async {
    try {
      final file = await _file;
      await file.parent.create(recursive: true);
      // Takes its real name only once it is complete.
      final part = await File('${file.path}.part').writeAsBytes(png);
      await part.rename(file.path);
      value = png;
      return true;
    } catch (e) {
      debugPrint('Profile picture error: $e');
      return false;
    }
  }

  Future<void> remove() async {
    value = null;
    try {
      final file = await _file;
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Profile picture error: $e');
    }
  }
}
