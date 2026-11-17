import 'package:audio_player_simple/domain/entities/playlist.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/presentation/pages/playlist_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

void main() {
  setUpAll(() {
    registerFallbacks();
    installHydratedStorage();
  });

  Widget wrap(AudioPlayerBloc bloc, PlaylistBloc playlistBloc, Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: bloc),
        BlocProvider<SettingsCubit>.value(value: makeSettings()),
        BlocProvider<PlaylistBloc>.value(value: playlistBloc),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('shows the track count and the tracks', (tester) async {
    final playlistBloc = PlaylistBloc();
    addTearDown(playlistBloc.close);
    final env = await initBloc(
      tracks: [makeTrack(id: '1', title: 'Zebra', path: '/music/a.mp3')],
    );
    await addAndWait(playlistBloc, const CreatePlaylistEvent('Mix', trackId: '1'));
    final created = (playlistBloc.state as PlaylistLoaded).playlists.single;

    await tester.pumpWidget(wrap(env.bloc, playlistBloc, PlaylistDetailPage(playlist: created)));
    await settle(tester);

    expect(find.text('1 track'), findsOneWidget);
    expect(find.text('Zebra'), findsOneWidget);
  });

  testWidgets('play all sets the queue', (tester) async {
    final playlistBloc = PlaylistBloc();
    addTearDown(playlistBloc.close);
    final env = await initBloc(
      tracks: [makeTrack(id: '1', title: 'Zebra', path: '/music/a.mp3')],
    );
    await addAndWait(playlistBloc, const CreatePlaylistEvent('Mix', trackId: '1'));
    final created = (playlistBloc.state as PlaylistLoaded).playlists.single;

    await tester.pumpWidget(wrap(env.bloc, playlistBloc, PlaylistDetailPage(playlist: created)));
    await settle(tester);

    await tester.tap(find.text('Play all'));
    await settle(tester);

    verify(() => env.repository.loadPlaylist(any())).called(1);
    verify(() => env.repository.playTrack(any())).called(1);
  });

  testWidgets('removing a track empties the playlist', (tester) async {
    final playlistBloc = PlaylistBloc();
    addTearDown(playlistBloc.close);
    final env = await initBloc(
      tracks: [makeTrack(id: '1', title: 'Zebra', path: '/music/a.mp3')],
    );
    await addAndWait(playlistBloc, const CreatePlaylistEvent('Mix', trackId: '1'));
    final created = (playlistBloc.state as PlaylistLoaded).playlists.single;

    await tester.pumpWidget(wrap(env.bloc, playlistBloc, PlaylistDetailPage(playlist: created)));
    await settle(tester);
    expect(find.text('Zebra'), findsOneWidget);

    await addAndWait(playlistBloc, RemoveTrackFromPlaylistEvent(created.id, '1'), where: (s) => s.playlists.single.trackIds.isEmpty);
    await pumpModal(tester);

    expect((playlistBloc.state as PlaylistLoaded).playlists.single.trackIds,
        isEmpty);
    expect(find.text('This playlist is empty'), findsOneWidget);
  });

  testWidgets('swiping a track removes it and shows snackbar', (tester) async {
    final playlistBloc = PlaylistBloc();
    addTearDown(playlistBloc.close);
    final env = await initBloc(
      tracks: [makeTrack(id: '1', title: 'Zebra', path: '/music/a.mp3')],
    );
    await addAndWait(playlistBloc, const CreatePlaylistEvent('Mix', trackId: '1'));
    final created = (playlistBloc.state as PlaylistLoaded).playlists.single;

    await tester.pumpWidget(wrap(env.bloc, playlistBloc, PlaylistDetailPage(playlist: created)));
    await settle(tester);

    await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.textContaining('Removed'), findsOneWidget);
  });

  testWidgets('pops when playlist is deleted from state', (tester) async {
    final playlistBloc = PlaylistBloc();
    addTearDown(playlistBloc.close);
    final env = await initBloc(tracks: const []);
    final playlist = Playlist(
      id: 'gone',
      name: 'Gone',
      trackIds: const [],
      createdAt: DateTime(2024),
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AudioPlayerBloc>.value(value: env.bloc),
          BlocProvider<SettingsCubit>.value(value: makeSettings()),
          BlocProvider<PlaylistBloc>.value(value: playlistBloc),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PlaylistDetailPage(playlist: playlist),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PlaylistDetailPage), findsNothing);
  });
}
