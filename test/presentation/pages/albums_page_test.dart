import 'dart:async';

import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/presentation/pages/albums_page.dart';
import 'package:audio_player_simple/presentation/pages/track_list_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

class _MockAlbumsBloc extends Mock implements AudioPlayerBloc {}

void main() {
  setUpAll(() {
    registerFallbacks();
    mockArtworkChannel();
  });

  Widget wrap(AudioPlayerBloc bloc, Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: bloc),
        BlocProvider<SettingsCubit>.value(value: makeSettings()),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('renders the albums', (tester) async {
    final env = await initBloc(
      tracks: [makeTrack()],
      albums: const [
        AlbumInfo(id: 1, name: 'Album One', artist: 'Band', numOfSongs: 4),
      ],
    );

    await tester.pumpWidget(wrap(env.bloc, const AlbumsPage()));
    await settle(tester);

    expect(find.text('Album One'), findsOneWidget);
    expect(find.textContaining('4 tracks'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no albums',
      (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(env.bloc, const AlbumsPage()));
    await settle(tester);

    expect(find.text('No albums found'), findsOneWidget);
  });

  testWidgets('shows loading, error and not-loaded empty messages', (tester) async {
    final bloc = _MockAlbumsBloc();
    final controller = StreamController<AudioPlayerState>.broadcast();
    addTearDown(controller.close);
    when(() => bloc.stream).thenAnswer((_) => controller.stream);
    when(() => bloc.availableTracks).thenReturn(const []);
    when(() => bloc.albums).thenReturn(const []);
    when(() => bloc.artists).thenReturn(const []);
    when(() => bloc.close()).thenAnswer((_) async {});

    when(() => bloc.state).thenReturn(const AudioPlayerLoading());
    await tester.pumpWidget(wrap(bloc, const AlbumsPage()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    when(() => bloc.state).thenReturn(const AudioPlayerError('boom'));
    controller.add(const AudioPlayerError('boom'));
    await tester.pump();
    expect(find.text('boom'), findsOneWidget);

    when(() => bloc.state).thenReturn(const AudioPlayerInitial());
    controller.add(const AudioPlayerInitial());
    await tester.pump();
    expect(find.text('Library not loaded yet'), findsOneWidget);
  });

  testWidgets('tapping an album opens its track list', (tester) async {
    final track = makeTrack(id: '1', albumId: 1, title: 'Song A');
    final env = await initBloc(
      tracks: [track],
      albums: const [
        AlbumInfo(id: 1, name: 'Album One', artist: 'Band', numOfSongs: 1),
      ],
    );

    await tester.pumpWidget(wrap(env.bloc, const AlbumsPage()));
    await settle(tester);

    await tester.tap(find.text('Album One'));
    await pumpModal(tester);

    expect(find.byType(TrackListPage), findsOneWidget);
    expect(find.text('Song A'), findsOneWidget);
  });
}
