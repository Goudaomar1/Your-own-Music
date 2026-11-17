import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class ArtworkCache {
  static Directory? _dir;
  static bool _resolving = false;

  /// The ids of the artwork that is on disk. Keeps widgets from touching the
  /// disk on every build.
  static final Set<int> _ids = {};

  /// Bumped whenever new artwork lands in the cache, so widgets that show
  /// artwork can rebuild themselves.
  static final ValueNotifier<int> revision = ValueNotifier(0);

  static Future<void> ensure() async {
    if (_dir != null || _resolving) return;
    _resolving = true;
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}${Platform.pathSeparator}artwork_cache');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _dir = dir;

      // Remember the artwork already on disk.
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (!name.endsWith('.jpg')) continue;
        final id = int.tryParse(name.substring(0, name.length - 4));
        if (id != null) _ids.add(id);
      }
    } catch (_) {
      _dir = null;
    }
    _resolving = false;
  }

  static Directory? get directory => _dir;

  /// Whether artwork for [artworkId] is on disk.
  static bool has(int? artworkId) =>
      artworkId != null && _ids.contains(artworkId);

  static File? fileFor(int? artworkId) {
    final dir = _dir;
    if (dir == null || !has(artworkId)) return null;
    return File('${dir.path}${Platform.pathSeparator}$artworkId.jpg');
  }

  /// Remembers artwork that was just written.
  static void markCached(int id) {
    _ids.add(id);
  }

  /// Tells the artwork widgets that they can rebuild.
  static void notifyChanged() {
    revision.value++;
  }

  @visibleForTesting
  static void resetForTest() {
    _dir = null;
    _resolving = false;
    _ids.clear();
  }
}
