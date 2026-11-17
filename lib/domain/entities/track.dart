import 'package:equatable/equatable.dart';

class Track extends Equatable {
  final String? id;
  final String? title;
  final String? artist;
  final String? album;
  final int? albumId;
  final int? artistId;
  final String? path;
  final Duration? duration;
  final int? artworkId;
  final bool? isDownloaded;
  final int? sizeBytes;
  final String sizeFormatted;

  const Track({
    this.id,
    this.title,
    this.artist,
    this.album,
    this.albumId,
    this.artistId,
    this.path,
    this.duration,
    this.artworkId,
    this.isDownloaded,
    this.sizeBytes,
    this.sizeFormatted = 'Unknown',
  });

  Duration get durationOrZero => duration ?? Duration.zero;

  Track copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    int? albumId,
    int? artistId,
    String? path,
    Duration? duration,
    int? artworkId,
    bool? isDownloaded,
    int? sizeBytes,
    String? sizeFormatted,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      albumId: albumId ?? this.albumId,
      artistId: artistId ?? this.artistId,
      path: path ?? this.path,
      duration: duration ?? this.duration,
      artworkId: artworkId ?? this.artworkId,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      sizeFormatted: sizeFormatted ?? this.sizeFormatted,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        artist,
        album,
        albumId,
        artistId,
        path,
        duration,
        artworkId,
        isDownloaded,
        sizeBytes,
        sizeFormatted,
      ];
}

class AlbumInfo extends Equatable {
  final int id;
  final String name;
  final String artist;
  final int numOfSongs;

  const AlbumInfo({
    required this.id,
    required this.name,
    required this.artist,
    required this.numOfSongs,
  });

  @override
  List<Object?> get props => [id, name, artist, numOfSongs];
}

class ArtistInfo extends Equatable {
  final int id;
  final String name;
  final int numberOfTracks;

  const ArtistInfo({
    required this.id,
    required this.name,
    required this.numberOfTracks,
  });

  @override
  List<Object?> get props => [id, name, numberOfTracks];
}

class FolderInfo extends Equatable {
  final String path;
  final String name;
  final List<Track> tracks;

  const FolderInfo({
    required this.path,
    required this.name,
    required this.tracks,
  });

  static List<FolderInfo> groupTracks(List<Track> tracks) {
    final Map<String, List<Track>> byFolder = {};
    for (final t in tracks) {
      final path = t.path;
      if (path == null || path.isEmpty) continue;
      final normalized = path.replaceAll('\\', '/');
      final idx = normalized.lastIndexOf('/');
      final folder = idx > 0 ? normalized.substring(0, idx) : normalized;
      byFolder.putIfAbsent(folder, () => []).add(t);
    }
    final folders = byFolder.entries
        .map((e) => FolderInfo(
              path: e.key,
              name: e.key.split('/').where((s) => s.isNotEmpty).lastOrNull ?? e.key,
              tracks: e.value,
            ))
        .toList();
    folders.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return folders;
  }

  @override
  List<Object?> get props => [path, tracks];
}
