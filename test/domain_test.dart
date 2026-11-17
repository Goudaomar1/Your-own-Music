import 'package:flutter_test/flutter_test.dart';
import 'package:audio_player_simple/domain/entities/playlist.dart';
import 'package:audio_player_simple/domain/entities/track.dart';

void main() {
  group('Playlist', () {
    test('JSON round-trip preserves all fields', () {
      final playlist = Playlist(
        id: '42',
        name: 'Road trip',
        trackIds: const ['1', '2', '3'],
        createdAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );

      final restored = Playlist.fromJson(playlist.toJson());

      expect(restored.id, playlist.id);
      expect(restored.name, playlist.name);
      expect(restored.trackIds, playlist.trackIds);
      expect(restored.createdAt, playlist.createdAt);
    });

    test('empty trackIds defaults to empty list', () {
      final playlist = Playlist(
        id: '1',
        name: 'Empty',
        createdAt: DateTime.now(),
      );
      expect(playlist.trackIds, isEmpty);
    });

    test('copyWith replaces only given fields', () {
      final playlist = Playlist(
        id: '1',
        name: 'Old',
        trackIds: const ['a'],
        createdAt: DateTime.now(),
      );

      final renamed = playlist.copyWith(name: 'New');

      expect(renamed.name, 'New');
      expect(renamed.trackIds, playlist.trackIds);
      expect(renamed.createdAt, playlist.createdAt);
    });
  });

  group('FolderInfo.groupTracks', () {
    test('groups tracks by parent directory and sorts by folder name', () {
      final tracks = [
        _track(id: '1', title: 'B song', path: '/storage/music/B.mp3'),
        _track(id: '2', title: 'A song', path: '/storage/downloads/A.mp3'),
        _track(id: '3', title: 'C song', path: '/storage/music/C.mp3'),
      ];

      final folders = FolderInfo.groupTracks(tracks);

      expect(folders.length, 2);
      expect(folders.first.name, 'downloads');
      expect(folders.last.name, 'music');
      expect(folders.last.tracks.length, 2);
    });

    test('ignores tracks without a path', () {
      final folders = FolderInfo.groupTracks([_track(id: '1')]);
      expect(folders, isEmpty);
    });
  });

  group('Track', () {
    test('deduplicates on id equality via props', () {
      final a = _track(id: '7', path: '/a.mp3');
      final b = _track(id: '7', path: '/a.mp3');
      expect(a, equals(b));
    });

    test('durationOrZero never returns null', () {
      expect(_track(id: '1').durationOrZero, Duration.zero);
    });
  });
}

Track _track({String? id, String? title, String? path}) {
  return Track(
    id: id,
    title: title,
    path: path,
    duration: null,
  );
}
