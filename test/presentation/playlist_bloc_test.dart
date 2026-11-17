import 'package:audio_player_simple/domain/entities/playlist.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_helpers.dart';

void main() {
  late PlaylistBloc bloc;

  setUpAll(() {
    registerFallbacks();
    installHydratedStorage();
  });

  setUp(() {
    bloc = PlaylistBloc();
  });

  tearDown(() async {
    await bloc.close();
  });

  PlaylistLoaded loaded() => bloc.state as PlaylistLoaded;

  group('create', () {
    test('adds a playlist', () async {
      bloc.add(const CreatePlaylistEvent('Road trip'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);

      expect(loaded().playlists.length, 1);
      expect(loaded().playlists.first.name, 'Road trip');
      expect(loaded().playlists.first.trackIds, isEmpty);
    });

    test('with a track id puts the track in the playlist', () async {
      bloc.add(const CreatePlaylistEvent('Road trip', trackId: '42'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);

      expect(loaded().playlists.single.trackIds, ['42']);
    });

    test('with an empty name is refused', () async {
      bloc.add(const CreatePlaylistEvent('   '));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(loaded().playlists, isEmpty);
    });

    test('with a duplicate name is refused', () async {
      bloc.add(const CreatePlaylistEvent('Road trip'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);
      bloc.add(const CreatePlaylistEvent('road trip'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(loaded().playlists.length, 1);
    });
  });

  group('rename, delete and tracks', () {
    test('rename changes the name', () async {
      bloc.add(const CreatePlaylistEvent('Old'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);
      final id = loaded().playlists.single.id;

      bloc.add(RenamePlaylistEvent(id, 'New'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(loaded().playlists.single.name, 'New');
    });

    test('rename with an empty name is refused', () async {
      bloc.add(const CreatePlaylistEvent('Old'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);
      final id = loaded().playlists.single.id;

      bloc.add(RenamePlaylistEvent(id, '  '));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(loaded().playlists.single.name, 'Old');
    });

    test('delete removes the playlist', () async {
      bloc.add(const CreatePlaylistEvent('Road trip'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);
      final id = loaded().playlists.single.id;

      bloc.add(DeletePlaylistEvent(id));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(loaded().playlists, isEmpty);
    });

    test('add track adds it once', () async {
      bloc.add(const CreatePlaylistEvent('Road trip'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);
      final id = loaded().playlists.single.id;

      bloc.add(AddTrackToPlaylistEvent(id, '1'));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      bloc.add(AddTrackToPlaylistEvent(id, '1'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(loaded().playlists.single.trackIds, ['1']);
    });

    test('remove track removes it', () async {
      bloc.add(const CreatePlaylistEvent('Road trip', trackId: '1'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);
      final id = loaded().playlists.single.id;

      bloc.add(RemoveTrackFromPlaylistEvent(id, '1'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(loaded().playlists.single.trackIds, isEmpty);
    });

    test('containsTrack finds the track', () async {
      bloc.add(const CreatePlaylistEvent('Road trip', trackId: '1'));
      await bloc.stream.firstWhere((s) => s is PlaylistLoaded);
      final id = loaded().playlists.single.id;

      expect(loaded().containsTrack(id, '1'), isTrue);
      expect(loaded().containsTrack(id, '2'), isFalse);
      expect(loaded().containsTrack('nope', '1'), isFalse);
    });
  });

  group('persistence and states', () {
    test('PlaylistInitial and LoadPlaylistsEvent can be constructed', () {
      expect(PlaylistInitial(), isA<PlaylistState>());
      expect(const PlaylistInitial(), isA<PlaylistState>());
      expect(LoadPlaylistsEvent(), isA<PlaylistEvent>());
      expect(const LoadPlaylistsEvent(), isA<PlaylistEvent>());
      bloc.add(LoadPlaylistsEvent());
    });

    test('toJson and fromJson round-trip', () {
      final playlist = Playlist(
        id: '1',
        name: 'Road trip',
        trackIds: const ['1', '2'],
        createdAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );

      final json = playlist.toJson();
      expect(json['name'], 'Road trip');
      expect(json['trackIds'], ['1', '2']);

      final restored = Playlist.fromJson(json);
      expect(restored.id, '1');
      expect(restored.trackIds, ['1', '2']);
    });

    test('fromJson with no playlists gives an empty list', () {
      final state = bloc.fromJson(<String, dynamic>{});

      expect((state as PlaylistLoaded).playlists, isEmpty);
    });

    test('fromJson restores playlists', () {
      final state = bloc.fromJson({
        'playlists': [
          {
            'id': '1',
            'name': 'Road trip',
            'trackIds': ['a', 'b'],
            'createdAt': 1700000000000,
          }
        ]
      });

      final loaded = state as PlaylistLoaded;
      expect(loaded.playlists.single.name, 'Road trip');
      expect(loaded.playlists.single.trackIds, ['a', 'b']);
    });

    test('fromJson with a corrupt map gives an empty list', () {
      final state = bloc.fromJson({'playlists': 'not a list'});

      expect((state as PlaylistLoaded).playlists, isEmpty);
    });
  });
}
