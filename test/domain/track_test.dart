import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Track', () {
    test('props cover every field, including isDownloaded', () {
      final a = makeTrack(isDownloaded: true);
      final b = makeTrack(isDownloaded: false);

      expect(a, isNot(equals(b)));
    });

    test('copyWith replaces only the given fields', () {
      final track = makeTrack(title: 'Old');
      final renamed = track.copyWith(title: 'New');

      expect(renamed.title, 'New');
      expect(renamed.artist, track.artist);
      expect(renamed.id, track.id);
      expect(renamed.path, track.path);
      expect(renamed.duration, track.duration);
    });

    test('copyWith with no args preserves all fields', () {
      final track = makeTrack();
      final same = track.copyWith();
      expect(same, equals(track));
      expect(same.title, track.title);
    });

    test('durationOrZero is zero when the duration is null', () {
      expect(makeTrack(duration: null).durationOrZero, Duration.zero);
    });

    test('durationOrZero returns the duration when it is set', () {
      final duration = const Duration(seconds: 42);
      expect(makeTrack(duration: duration).durationOrZero, duration);
    });

    test('tracks with the same values are equal', () {
      expect(makeTrack(), equals(makeTrack()));
    });
  });

  group('FolderInfo.groupTracks', () {
    test('groups tracks by their parent folder', () {
      final folders = FolderInfo.groupTracks([
        makeTrack(id: '1', path: '/storage/music/a.mp3'),
        makeTrack(id: '2', path: '/storage/music/b.mp3'),
        makeTrack(id: '3', path: '/storage/downloads/c.mp3'),
      ]);

      expect(folders.length, 2);
      final music = folders.firstWhere((f) => f.name == 'music');
      expect(music.tracks.length, 2);
      expect(music.path, '/storage/music');
    });

    test('sorts the folders by name', () {
      final folders = FolderInfo.groupTracks([
        makeTrack(id: '1', path: '/storage/music/a.mp3'),
        makeTrack(id: '2', path: '/storage/downloads/c.mp3'),
      ]);

      expect(folders.map((f) => f.name).toList(), ['downloads', 'music']);
    });

    test('ignores tracks without a path', () {
      expect(FolderInfo.groupTracks([makeTrack(path: null)]), isEmpty);
      expect(
        FolderInfo.groupTracks([makeTrack(path: '')]),
        isEmpty,
      );
    });

    test('handles Windows backslash paths', () {
      final folders = FolderInfo.groupTracks([
        makeTrack(id: '1', path: r'C:\Music\a.mp3'),
      ]);

      expect(folders.length, 1);
      expect(folders.first.name, 'Music');
      expect(folders.first.tracks.length, 1);
    });
  });

  group('AlbumInfo and ArtistInfo', () {
    test('compare by value', () {
      const album = AlbumInfo(id: 1, name: 'A', artist: 'B', numOfSongs: 3);
      const sameAlbum = AlbumInfo(id: 1, name: 'A', artist: 'B', numOfSongs: 3);
      const artist = ArtistInfo(id: 1, name: 'A', numberOfTracks: 3);
      const sameArtist =
          ArtistInfo(id: 1, name: 'A', numberOfTracks: 3);

      expect(album, equals(sameAlbum));
      expect(artist, equals(sameArtist));
      expect(album, isNot(equals(const AlbumInfo(
        id: 2,
        name: 'A',
        artist: 'B',
        numOfSongs: 3,
      ))));
      expect(artist.props, [1, 'A', 3]);
      expect(
        artist,
        isNot(equals(const ArtistInfo(id: 1, name: 'A', numberOfTracks: 4))),
      );
    });
  });

  group('FolderInfo', () {
    test('props compare by path and tracks', () {
      final a = FolderInfo(path: '/m', name: 'm', tracks: [makeTrack()]);
      final b = FolderInfo(path: '/m', name: 'm', tracks: [makeTrack()]);
      final c = FolderInfo(path: '/n', name: 'n', tracks: [makeTrack()]);
      expect(a, equals(b));
      expect(a.props, [a.path, a.tracks]);
      expect(a, isNot(equals(c)));
    });
  });
}

Track makeTrack({
  String? id = '1',
  String? title = 'Song',
  String? artist = 'Artist',
  String? album = 'Album',
  int? albumId = 10,
  int? artistId = 20,
  String? path = '/music/song.mp3',
  Duration? duration = const Duration(minutes: 3),
  int? artworkId = 1,
  bool? isDownloaded = true,
  int? sizeBytes = 1024,
  String sizeFormatted = '1.00 KB',
}) {
  return Track(
    id: id,
    title: title,
    artist: artist,
    album: album,
    albumId: albumId,
    artistId: artistId,
    path: path,
    duration: duration,
    artworkId: artworkId,
    isDownloaded: isDownloaded,
    sizeBytes: sizeBytes,
    sizeFormatted: sizeFormatted,
  );
}
