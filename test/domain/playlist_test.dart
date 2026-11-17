import 'package:audio_player_simple/domain/entities/playlist.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Playlist', () {
    test('toJson and fromJson round-trip every field', () {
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

    test('fromJson without trackIds gives an empty list', () {
      final playlist = Playlist.fromJson({
        'id': '1',
        'name': 'Empty',
        'createdAt': 1700000000000,
      });

      expect(playlist.trackIds, isEmpty);
    });

    test('fromJson throws when the id has the wrong type', () {
      expect(
        () => Playlist.fromJson({'id': 1, 'name': 'x', 'createdAt': 0}),
        throwsA(isA<TypeError>()),
      );
    });

    test('copyWith replaces only the given fields', () {
      final playlist = Playlist(
        id: '1',
        name: 'Old',
        trackIds: const ['a'],
        createdAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );

      final renamed = playlist.copyWith(name: 'New');

      expect(renamed.name, 'New');
      expect(renamed.id, playlist.id);
      expect(renamed.trackIds, playlist.trackIds);
      expect(renamed.createdAt, playlist.createdAt);
    });

    test('props compare by value', () {
      final created = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final a = Playlist(id: '1', name: 'A', createdAt: created);
      final b = Playlist(id: '1', name: 'A', createdAt: created);

      expect(a, equals(b));
      expect(a, isNot(equals(Playlist(id: '2', name: 'A', createdAt: created))));
    });
  });
}
