import 'dart:async';

import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/widgets/mini_player_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

void main() {
  setUpAll(registerFallbacks);

  Widget wrap(AudioPlayerBloc bloc, Widget child) {
    return BlocProvider<AudioPlayerBloc>.value(
      value: bloc,
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  Future<void> startPlaying(
    ({MockAudioRepository repository, AudioPlayerBloc bloc}) env,
    WidgetTester tester,
  ) async {
    final playing = env.bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
    env.bloc.add(PlayTrackEvent(makeTrack(title: 'Zebra')));
    await playing;
    await tester.pump();
  }

  testWidgets('is hidden when nothing is playing', (tester) async {
    final env = await initBloc();

    await tester.pumpWidget(wrap(env.bloc, MiniPlayerBar()));

    expect(find.byIcon(Icons.play_arrow), findsNothing);
    expect(find.byIcon(Icons.pause), findsNothing);
  });

  testWidgets('is shown when a track is playing', (tester) async {
    final env = await initBloc(tracks: [makeTrack(title: 'Zebra')]);

    await tester.pumpWidget(wrap(env.bloc, const MiniPlayerBar()));
    await startPlaying(env, tester);

    expect(find.text('Zebra'), findsOneWidget);
  });

  testWidgets('shows paused state and opens now playing sheet on tap',
      (tester) async {
    final env = await initBloc(tracks: [makeTrack(title: 'Zebra')]);
    await tester.pumpWidget(wrap(env.bloc, const MiniPlayerBar()));
    await startPlaying(env, tester);

    env.bloc.add(const PauseTrackEvent());
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
    await tester.pump();

    expect(find.text('Zebra'), findsOneWidget);
    await tester.tap(find.text('Zebra'));
    await pumpModal(tester);
    expect(find.text('Zebra'), findsWidgets);
  });

  testWidgets('stays visible while a rescan is in flight', (tester) async {
    final env = await initBloc(tracks: [makeTrack(title: 'Zebra')]);
    await tester.pumpWidget(wrap(env.bloc, const MiniPlayerBar()));
    await startPlaying(env, tester);

    // Pause first so the rescan takes the "keep the paused track" path.
    env.bloc.add(const PauseTrackEvent());
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
    await tester.pump();

    // Hold the scan open so the bar can be observed during Loading.
    final scan = Completer<List<Track>>();
    when(() => env.repository.scanLocalMusic()).thenAnswer((_) => scan.future);
    when(() => env.repository.scanAlbums()).thenAnswer((_) async => []);
    when(() => env.repository.scanArtists()).thenAnswer((_) async => []);

    final loaded = env.bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
    env.bloc.add(const InitializeAppEvent());
    await tester.pump();
    await tester.pump();

    expect(env.bloc.state, isA<AudioPlayerLoading>());
    expect(find.text('Zebra'), findsOneWidget);

    scan.complete([makeTrack(title: 'Zebra')]);
    await loaded;
    await settle(tester);
    expect(find.text('Zebra'), findsOneWidget);
  });
}
