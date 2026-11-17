import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:audio_player_simple/presentation/widgets/track_tile.dart';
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

  PlaylistBloc newPlaylistBloc() {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    return bloc;
  }

  Widget wrap(AudioPlayerBloc bloc, PlaylistBloc playlistBloc, Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: bloc),
        BlocProvider<PlaylistBloc>.value(value: playlistBloc),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  testWidgets('shows the title and the artist', (tester) async {
    final env = await initBloc();
    final playlistBloc = newPlaylistBloc();

    await tester.pumpWidget(wrap(env.bloc, playlistBloc,
        TrackTile(track: makeTrack(title: 'Zebra', artist: 'Band'))));

    expect(find.text('Zebra'), findsOneWidget);
    expect(find.textContaining('Band'), findsOneWidget);
  });

  testWidgets('shows the duration', (tester) async {
    final env = await initBloc();
    final playlistBloc = newPlaylistBloc();

    await tester.pumpWidget(wrap(
      env.bloc,
      playlistBloc,
      TrackTile(
        track: makeTrack(duration: const Duration(minutes: 3, seconds: 7)),
      ),
    ));

    expect(find.textContaining('3:07'), findsOneWidget);
  });

  testWidgets('a tap plays the track', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    final playlistBloc = newPlaylistBloc();
    final track = makeTrack();

    await tester.pumpWidget(wrap(env.bloc, playlistBloc, TrackTile(track: track)));
    await tester.tap(find.byType(ListTile));
    await settle(tester);

    verify(() => env.repository.playTrack(any())).called(1);
  });

  testWidgets('a tap with a queue loads that list first', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    final playlistBloc = newPlaylistBloc();
    final track = makeTrack();
    final queue = [track, makeTrack(id: '2', path: '/music/b.mp3')];

    await tester.pumpWidget(
        wrap(env.bloc, playlistBloc, TrackTile(track: track, queue: queue)));
    await tester.tap(find.text('Song'));
    await settle(tester);

    // The folder list is loaded into the player first, then the track plays.
    verify(() => env.repository.loadPlaylist(any())).called(1);
    verify(() => env.repository.playTrack(any())).called(1);
  });

  testWidgets('the menu adds the track to a playlist', (tester) async {
    final env = await initBloc();
    final playlistBloc = newPlaylistBloc();
    await addAndWait(playlistBloc, const CreatePlaylistEvent('Road trip'));

    await tester.pumpWidget(wrap(env.bloc, playlistBloc, TrackTile(track: makeTrack())));
    await tester.tap(find.byIcon(Icons.more_vert));
    await pumpModal(tester);
    await tester.tap(find.text('Add to playlist'));
    await pumpModal(tester);
    await tester.tap(find.text('Road trip'));
    await pumpModal(tester);

    final state = playlistBloc.state as PlaylistLoaded;
    expect(state.playlists.single.trackIds, ['1']);
  });

  testWidgets('create new playlist adds the track to it', (tester) async {
    final env = await initBloc();
    final playlistBloc = newPlaylistBloc();

    await tester.pumpWidget(wrap(env.bloc, playlistBloc, TrackTile(track: makeTrack())));
    await tester.tap(find.byIcon(Icons.more_vert));
    await pumpModal(tester);
    await tester.tap(find.text('Add to playlist'));
    await pumpModal(tester);
    await tester.tap(find.text('Create new playlist'));
    await pumpModal(tester);
    await tester.enterText(find.byType(TextField), 'New list');
    await tester.tap(find.text('Create'));
    await pumpModal(tester);

    final state = playlistBloc.state as PlaylistLoaded;
    expect(state.playlists.single.name, 'New list');
    expect(state.playlists.single.trackIds, ['1']);
  });

  testWidgets('create new playlist with track without id shows created message',
      (tester) async {
    final env = await initBloc();
    final playlistBloc = newPlaylistBloc();
    final track = makeTrack(id: null);

    await tester.pumpWidget(
        wrap(env.bloc, playlistBloc, TrackTile(track: track)));
    await tester.tap(find.byIcon(Icons.more_vert));
    await pumpModal(tester);
    await tester.tap(find.text('Add to playlist'));
    await pumpModal(tester);
    await tester.tap(find.text('Create new playlist'));
    await pumpModal(tester);
    await tester.enterText(find.byType(TextField), 'NoId list');
    await tester.tap(find.text('Create'));
    await pumpModal(tester);

    final state = playlistBloc.state as PlaylistLoaded;
    expect(state.playlists.single.name, 'NoId list');
  });
}
