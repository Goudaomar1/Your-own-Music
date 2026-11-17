import 'dart:io';

import 'package:audio_player_simple/core/utils/artwork_cache.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('artwork_cache_test');
    for (final name in [
      'plugins.flutter.io/path_provider',
      'plugins.flutter.io/path_provider_windows',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        MethodChannel(name),
        (call) async => tempDir.path,
      );
    }
    await ArtworkCache.ensure();
  });

  tearDownAll(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('fileFor returns null for a null id', () {
    expect(ArtworkCache.fileFor(null), isNull);
  });

  test('fileFor returns null for an id that is not cached', () {
    expect(ArtworkCache.fileFor(999), isNull);
  });

  test('fileFor returns the file in the cache folder for a cached id', () {
    ArtworkCache.markCached(42);

    final file = ArtworkCache.fileFor(42);

    expect(file, isNotNull);
    expect(file!.path, endsWith('42.jpg'));
  });

  test('has reports which ids are cached', () {
    expect(ArtworkCache.has(77), isFalse);
    ArtworkCache.markCached(77);
    expect(ArtworkCache.has(77), isTrue);
    expect(ArtworkCache.has(null), isFalse);
  });

  test('directory getter returns cache directory', () {
    expect(ArtworkCache.directory, isNotNull);
  });

  test('ensure scans existing artwork files and ignores others', () async {
    ArtworkCache.resetForTest();
    final dir = Directory('${tempDir.path}${Platform.pathSeparator}artwork_cache');
    await dir.create(recursive: true);
    await File('${dir.path}${Platform.pathSeparator}55.jpg').writeAsBytes([1]);
    await File('${dir.path}${Platform.pathSeparator}bad.txt').writeAsBytes([1]);
    await File('${dir.path}${Platform.pathSeparator}nope.jpg').writeAsBytes([1]);
    await Directory('${dir.path}${Platform.pathSeparator}subdir').create();

    await ArtworkCache.ensure();

    expect(ArtworkCache.has(55), isTrue);
    expect(ArtworkCache.has(null), isFalse);
    // 'nope.jpg' should not parse as int id
    expect(ArtworkCache.fileFor(55), isNotNull);
  });

  test('notifyChanged bumps the revision so the widgets rebuild', () {
    final before = ArtworkCache.revision.value;

    ArtworkCache.notifyChanged();

    expect(ArtworkCache.revision.value, before + 1);
  });
}
