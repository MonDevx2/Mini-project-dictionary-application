import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app_state.dart';

/// A version of the app that can be downloaded.
class Release {
  const Release(this.version, this.url, this.size, this.sha256);

  /// Reads GitHub's answer about a release. Null if it has no APK, or does not
  /// look the way the releases of this app do.
  static Release? fromJson(Object? json, {String from = Updater.files}) {
    if (json
        case {
          'tag_name': final String tag,
          'assets': final List<Object?> assets,
        }) {
      final version = tag.startsWith('v') ? tag.substring(1) : tag;
      if (parts(version) == null) return null;
      for (final a in assets) {
        if (a
            case {
              'name': final String name,
              'browser_download_url': final String url,
              'size': final int size,
              'digest': final String digest,
            }
            when name.endsWith('.apk') &&
                url.startsWith(from) &&
                size > 0 &&
                size <= maxSize &&
                RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest)) {
          return Release(version, url, size, digest.substring(7));
        }
      }
    }
    return null;
  }

  /// Far more than the app needs; a larger file is not one of ours.
  static const maxSize = 300 << 20;

  final String version;
  final String url;
  final int size;
  final String sha256;

  /// The three numbers of a version such as 3.4.0.
  static List<int>? parts(String version) {
    final m = RegExp(r'^(\d{1,6})\.(\d{1,6})\.(\d{1,6})$').firstMatch(version);
    return m == null ? null : [for (var i = 1; i <= 3; i++) int.parse(m[i]!)];
  }

  bool isNewerThan(String other) {
    final a = parts(version)!, b = parts(other)!;
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] > b[i];
    }
    return false;
  }
}

/// Why an update did not go through.
enum UpdateProblem {
  /// Android asks the user to let this app install apps first.
  notAllowed,

  /// The new version is signed with another key: it cannot go over this one.
  otherKey,
  download,

  /// The user, or something that guards the phone, said no to Android's
  /// question.
  cancelled,
  install,
}

/// Looks for a newer version among the releases on GitHub, and installs it
/// over this one when the user says so. Android only: an iPhone takes apps
/// from nowhere but the App Store.
class Updater extends ChangeNotifier {
  Updater._();
  static final Updater instance = Updater._();

  static const _repo = 'MonDevx2/Mini-project-dictionary-application';
  static const files = 'https://github.com/$_repo/releases/download/';
  static const latest = 'https://api.github.com/repos/$_repo/releases/latest';

  static const _channel = MethodChannel('dictionary/update');

  /// Without an answer for this long, the connection counts as lost.
  static const patience = Duration(seconds: 20);

  /// Where to look; replaced in tests.
  @visibleForTesting
  static ({String latest, String files}) source =
      (latest: latest, files: files);

  AppState? _app;
  String _current = '';
  AppLifecycleListener? _lifecycle;

  Release? _found;
  double? _progress;
  bool _installing = false;
  UpdateProblem? _problem;

  /// Counts the attempts, so that one that was given up changes nothing.
  int _attempt = 0;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// The newer version, if there is one.
  Release? get found => _found;

  /// How much of it is downloaded, from 0 to 1; null when not downloading.
  double? get progress => _progress;
  bool get installing => _installing;
  UpdateProblem? get problem => _problem;

  /// Whether to tell the user on the first page.
  bool get worthTelling =>
      _found != null &&
      (_progress != null ||
          _installing ||
          _found!.version != _app?.skippedVersion);

  Future<void> start(AppState app, String current) async {
    _app = app;
    _current = current;
    _attempt++;
    _found = _progress = _problem = null;
    _installing = false;
    _lifecycle?.dispose();
    _lifecycle = AppLifecycleListener(onShow: _backFromSettings);
    final wanted = app.wantsUpdate;
    if (wanted) await app.keepWantsUpdate(false);
    if (wanted || app.checkUpdates) await check();
    // Goes on where Android closed the app.
    if (wanted && await _ask('allowed')) await update();
  }

  /// Asks GitHub for the latest version. False if there was no answer.
  Future<bool> check() async {
    if (!supported) return false;
    final attempt = _attempt;
    try {
      final body = await _get(source.latest, (response) async {
        final bytes = <int>[];
        await for (final part in response.timeout(patience)) {
          bytes.addAll(part);
          if (bytes.length > 1 << 20) throw const HttpException('Too long');
        }
        return utf8.decode(bytes);
      });
      final release = Release.fromJson(jsonDecode(body), from: source.files);
      if (attempt != _attempt) return true;
      _found =
          release != null && release.isNewerThan(_current) ? release : null;
      await _clearOld();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Updater error: $e');
      return false;
    }
  }

  /// Downloads the new version and hands it to Android. The app closes when
  /// Android puts the new one in its place.
  Future<void> update() async {
    final release = _found;
    if (release == null || _progress != null) return;
    final attempt = ++_attempt;
    void set({double? progress, bool installing = false, UpdateProblem? why}) {
      if (attempt != _attempt) return;
      _progress = progress;
      _installing = installing;
      _problem = why;
      notifyListeners();
    }

    set(progress: 0);
    try {
      if (await _ask('temporaryKey')) {
        return set(why: UpdateProblem.otherKey);
      }
      if (!await _ask('allowed')) return set(why: UpdateProblem.notAllowed);
      final File file;
      try {
        file = await _download(release, (p) {
          if (attempt != _attempt) throw const _GivenUp();
          // The bar cannot show steps smaller than these.
          if (p - (_progress ?? 0) >= 0.01) set(progress: p);
        });
      } on _GivenUp {
        return;
      } catch (e) {
        debugPrint('Updater error: $e');
        return set(why: UpdateProblem.download);
      }
      set(installing: true);
      await _channel.invokeMethod<void>('install', file.path);
      set();
    } on PlatformException catch (e) {
      debugPrint('Updater error: $e');
      set(
          why: switch (e.code) {
        'cancelled' => UpdateProblem.cancelled,
        'otherKey' => UpdateProblem.otherKey,
        _ => UpdateProblem.install,
      });
    } on MissingPluginException {
      set(why: UpdateProblem.install);
    }
  }

  /// Stops a download.
  void cancel() {
    _attempt++;
    _progress = null;
    _problem = null;
    notifyListeners();
  }

  /// Opens the phone's setting that lets this app install apps. Android closes
  /// the app as soon as the user turns it on.
  Future<void> openSettings() async {
    await _app?.keepWantsUpdate(true);
    await _open('openSettings');
  }

  /// Opens the page with all versions in the browser.
  Future<void> openPage() => _open('openPage');

  /// Goes on with the update once the user has allowed it, on a phone that
  /// left the app open meanwhile.
  Future<void> _backFromSettings() async {
    if (_problem != UpdateProblem.notAllowed) return;
    await _app?.keepWantsUpdate(false);
    if (await _ask('allowed')) await update();
  }

  Future<void> _open(String what) async {
    try {
      await _channel.invokeMethod<void>(what);
    } catch (e) {
      debugPrint('Updater error: $e');
    }
  }

  Future<bool> _ask(String what) async {
    try {
      return await _channel.invokeMethod<bool>(what) ?? false;
    } catch (e) {
      debugPrint('Updater error: $e');
      return false;
    }
  }

  // The cache folder of the app, which Android empties when space runs out.
  static Directory get _folder =>
      Directory('${Directory.systemTemp.path}/update');

  static File _fileOf(Release r) =>
      File('${_folder.path}/dictionary-${r.version}.apk');

  /// Removes downloads that are of no use any more.
  Future<void> _clearOld() async {
    if (!await _folder.exists()) return;
    final keep = _found == null ? null : _fileOf(_found!).path;
    await for (final f in _folder.list()) {
      if (f.path != keep) await f.delete();
    }
  }

  static Future<File> _download(
      Release release, void Function(double) onProgress) async {
    final file = _fileOf(release);
    if (await file.exists() &&
        '${await sha256.bind(file.openRead()).first}' == release.sha256) {
      return file;
    }
    await _folder.create(recursive: true);
    final part = File('${file.path}.part');
    final out = part.openWrite();
    final Digest digest;
    try {
      digest = await _get(release.url, (response) {
        var got = 0;
        return sha256
            .bind(response.timeout(patience).map((bytes) {
              got += bytes.length;
              if (got > release.size) throw const HttpException('Too long');
              out.add(bytes);
              onProgress(got / release.size);
              return bytes;
            }))
            .first;
      });
    } finally {
      await out.close();
    }
    if ('$digest' != release.sha256) throw const HttpException('Damaged');
    return part.rename(file.path);
  }

  static Future<T> _get<T>(
      String url, Future<T> Function(HttpClientResponse) read) async {
    final client = HttpClient()
      ..connectionTimeout = patience
      ..userAgent = 'Dictionary';
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close().timeout(patience);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Status ${response.statusCode}');
      }
      return await read(response);
    } finally {
      client.close(force: true);
    }
  }
}

/// The user stopped the download.
class _GivenUp implements Exception {
  const _GivenUp();
}
