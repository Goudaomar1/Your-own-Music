import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/errors/audio_exceptions.dart';
import '../../core/utils/artwork_cache.dart';
import '../../core/utils/file_utils.dart';
import '../../domain/entities/audio_library_access.dart';
import '../../domain/entities/track.dart';

abstract class LocalAudioDataSource {
  Future<List<Track>> getAllTracks();
  Future<AudioLibraryAccess> getLibraryAccess();
  Future<AudioLibraryAccess> requestLibraryAccess();
  Future<bool> openLibrarySettings();
  Future<Uint8List?> getArtwork(int id);
  Future<void> cacheArtwork(List<Track> tracks);
  Future<List<AlbumInfo>> getAllAlbums();
  Future<List<ArtistInfo>> getAllArtists();
}

class LocalAudioDataSourceImpl implements LocalAudioDataSource {
  static const _deviceChannel = MethodChannel('audio_player/device');
  final OnAudioQuery _audioQuery;
  int? _sdkInt;

  LocalAudioDataSourceImpl({OnAudioQuery? query})
      : _audioQuery = query ?? OnAudioQuery();

  @visibleForTesting
  bool get platformIsAndroid => Platform.isAndroid;

  @visibleForTesting
  Future<int> getAndroidSdkInt() async {
    final sdkInt = await _deviceChannel.invokeMethod<int>('androidSdkInt');
    return sdkInt ?? (throw StateError('Android SDK version is unavailable'));
  }

  @visibleForTesting
  Future<PermissionStatus> getPermissionStatus(Permission permission) =>
      permission.status;

  @visibleForTesting
  Future<PermissionStatus> request(Permission permission) =>
      permission.request();

  Future<Permission> _androidAudioPermission() async {
    final sdkInt = _sdkInt ??= await getAndroidSdkInt();
    return sdkInt >= 33 ? Permission.audio : Permission.storage;
  }

  AudioLibraryAccess _libraryAccess(PermissionStatus status) =>
      switch (status) {
        PermissionStatus.granted => AudioLibraryAccess.granted,
        PermissionStatus.permanentlyDenied ||
        PermissionStatus.restricted =>
          AudioLibraryAccess.permanentlyDenied,
        _ => AudioLibraryAccess.denied,
      };

  @override
  Future<AudioLibraryAccess> getLibraryAccess() async {
    if (!platformIsAndroid) return AudioLibraryAccess.granted;
    return _libraryAccess(
        await getPermissionStatus(await _androidAudioPermission()));
  }

  @override
  Future<AudioLibraryAccess> requestLibraryAccess() async {
    final access = await getLibraryAccess();
    if (access != AudioLibraryAccess.denied) return access;
    return _libraryAccess(await request(await _androidAudioPermission()));
  }

  @override
  Future<bool> openLibrarySettings() => openAppSettings();

  Future<void> _requireLibraryAccess() async {
    if (await getLibraryAccess() != AudioLibraryAccess.granted) {
      throw AudioPermissionException(
          'Audio access is required to scan your library');
    }
  }

  @override
  Future<List<Track>> getAllTracks() async {
    await _requireLibraryAccess();
    final songs = await _audioQuery.querySongs(
      sortType: SongSortType.DATE_ADDED,
      orderType: OrderType.DESC_OR_GREATER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );

    final tracks = <Track>[];
    final Set<String> seenPaths = {};
    for (final s in songs) {
      final durationMs = s.duration ?? 0;
      final sizeBytes = s.size;
      if (durationMs <= 0 || sizeBytes <= 0) continue;

      final path = s.data;
      if (path.isEmpty) continue;
      if (_isTempFile(path)) continue;

      final key = path.toLowerCase();
      if (seenPaths.contains(key)) continue;
      seenPaths.add(key);

      tracks.add(Track(
        id: s.id.toString(),
        title: _cleanTitle(s.title),
        artist: _cleanName(s.artist),
        album: _cleanName(s.album),
        albumId: s.albumId,
        artistId: s.artistId,
        artworkId: s.id,
        path: path,
        duration: Duration(milliseconds: durationMs),
        sizeBytes: sizeBytes,
        sizeFormatted: FileUtils.formatFileSize(sizeBytes),
        isDownloaded: true,
      ));
    }

    tracks.sort((a, b) =>
        (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
    return tracks;
  }

  @override
  Future<Uint8List?> getArtwork(int id) async {
    try {
      return await _audioQuery.queryArtwork(
        id,
        ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG,
        size: 400,
        quality: 80,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cacheArtwork(List<Track> tracks) async {
    final dir = ArtworkCache.directory;
    if (dir == null) return;

    var count = 0;
    for (final track in tracks) {
      final id = track.artworkId;
      if (id == null || ArtworkCache.has(id)) continue;
      final file = File('${dir.path}${Platform.pathSeparator}$id.jpg');
      try {
        final bytes = await _audioQuery.queryArtwork(
          id,
          ArtworkType.AUDIO,
          format: ArtworkFormat.JPEG,
          size: 400,
          quality: 80,
        );
        if (bytes != null && bytes.isNotEmpty) {
          await file.writeAsBytes(bytes, flush: true);
          ArtworkCache.markCached(id);
          count++;
          if (count % 5 == 0) {
            ArtworkCache.notifyChanged();
            await Future<void>.delayed(Duration.zero);
          }
        }
      } catch (_) {
        continue;
      }
    }

    if (count > 0) {
      ArtworkCache.notifyChanged();
    }
  }

  @override
  Future<List<AlbumInfo>> getAllAlbums() async {
    await _requireLibraryAccess();
    final albums = await _audioQuery.queryAlbums(
      sortType: AlbumSortType.ALBUM,
      orderType: OrderType.ASC_OR_SMALLER,
      uriType: UriType.EXTERNAL,
    );
    return albums
        .map((a) => AlbumInfo(
              id: a.id,
              name: _normalizeRequired(a.album, fallback: 'Unknown Album'),
              artist: _cleanName(a.artist) ?? 'Unknown Artist',
              numOfSongs: a.numOfSongs,
            ))
        .toList();
  }

  @override
  Future<List<ArtistInfo>> getAllArtists() async {
    await _requireLibraryAccess();
    final artists = await _audioQuery.queryArtists(
      sortType: ArtistSortType.ARTIST,
      orderType: OrderType.ASC_OR_SMALLER,
      uriType: UriType.EXTERNAL,
    );
    return artists
        .map((a) => ArtistInfo(
              id: a.id,
              name: _normalizeRequired(a.artist, fallback: 'Unknown Artist'),
              numberOfTracks: a.numberOfTracks ?? 0,
            ))
        .toList();
  }

  bool _isTempFile(String path) {
    final lower = path.toLowerCase();
    const tempExt = ['.tmp', '.temp', '.part', '.crdownload', '.partial'];
    return tempExt.any(lower.endsWith);
  }

  String _cleanTitle(String raw) {
    final t = raw.trim();
    if (t.isEmpty || t == '<unknown>') return 'Unknown Title';
    return t;
  }

  String _normalizeRequired(String raw, {required String fallback}) {
    final t = raw.trim();
    if (t.isEmpty || t == '<unknown>') return fallback;
    return t;
  }

  String? _cleanName(String? raw) {
    if (raw == null) return null;
    final t = raw.trim();
    if (t.isEmpty || t == '<unknown>') return null;
    return t;
  }
}
