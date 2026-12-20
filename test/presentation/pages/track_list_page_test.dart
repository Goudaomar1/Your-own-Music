import 'package:audio_player_simple/domain/entities/audio_library_access.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/presentation/pages/track_list_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

void main() {
  setUpAll(registerFallbacks);

  final tracks = [
    makeTrack(id: '1', title: 'Zebra', path: '/music/a.mp3'),
    makeTrack(id: '2', title: 'Apple', path: '/music/b.mp3'),
  ];

  Widget wrap(AudioPlayerBloc bloc, Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: bloc),
        BlocProvider<SettingsCubit>.value(value: makeSettings()),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('lists the tracks', (tester) async {
    final env = await initBloc(tracks: tracks);

    await tester.pumpWidget(wrap(
      env.bloc,
      TrackListPage(title: 'Music', subtitle: 'Album', tracks: tracks),
    ));
    await settle(tester);

    expect(find.text('Zebra'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no tracks', (tester) async {
    final env = await initBloc(tracks: tracks);

    await tester.pumpWidget(wrap(
      env.bloc,
      const TrackListPage(title: 'Music', subtitle: 'Album', tracks: []),
    ));
    await settle(tester);

    expect(find.text('No tracks found'), findsOneWidget);
  });

  testWidgets('hides a previously opened list after audio access is revoked',
      (tester) async {
    final env = await initBloc(tracks: tracks);
    addTearDown(env.bloc.close);
    await tester.pumpWidget(wrap(
      env.bloc,
      TrackListPage(title: 'Music', subtitle: 'Album', tracks: tracks),
    ));
    await settle(tester);
    expect(find.text('Zebra'), findsOneWidget);

    when(() => env.repository.getLibraryAccess())
        .thenAnswer((_) async => AudioLibraryAccess.denied);
    env.bloc.add(const InitializeAppEvent.checkAccess());
    await settle(tester);
    expect(find.text('Zebra'), findsNothing);
    expect(find.byTooltip('Play all'), findsNothing);
    expect(find.text('Audio access is required'), findsOneWidget);
  });

  testWidgets('play all sets the queue and starts playing', (tester) async {
    final env = await initBloc(tracks: tracks);

    await tester.pumpWidget(wrap(
      env.bloc,
      TrackListPage(title: 'Music', subtitle: 'Album', tracks: tracks),
    ));
    await settle(tester);

    await tester.tap(find.byTooltip('Play all'));
    await settle(tester);

    verify(() => env.repository.loadPlaylist(any())).called(1);
    verify(() => env.repository.playTrack(any())).called(1);
  });

  testWidgets('shuffle all sets the queue and turns shuffle on',
      (tester) async {
    final env = await initBloc(tracks: tracks);

    await tester.pumpWidget(wrap(
      env.bloc,
      TrackListPage(title: 'Music', subtitle: 'Album', tracks: tracks),
    ));
    await settle(tester);

    await tester.tap(find.byTooltip('Shuffle all'));
    await settle(tester);

    verify(() => env.repository.loadPlaylist(any())).called(1);
    verify(() => env.repository.setShuffleMode(any())).called(1);
  });

  testWidgets('a tap queues the list', (tester) async {
    final env = await initBloc(tracks: tracks);

    await tester.pumpWidget(wrap(
      env.bloc,
      TrackListPage(title: 'Music', subtitle: 'Album', tracks: tracks),
    ));
    await settle(tester);

    await tester.tap(find.text('Zebra'));
    await settle(tester);

    verify(() => env.repository.loadPlaylist(any())).called(1);
    verify(() => env.repository.playTrack(any())).called(1);
  });
}
