import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/widgets/mini_player.dart';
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
    env.bloc.add(PlayTrackEvent(makeTrack()));
    await playing;
    await tester.pump();
  }

  testWidgets('shows the title and the artist', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(
      env.bloc,
      MiniPlayer(
        currentTrack: makeTrack(title: 'Zebra', artist: 'Band'),
        isPlaying: false,
      ),
    ));

    expect(find.text('Zebra'), findsOneWidget);
    expect(find.text('Band'), findsOneWidget);
  });

  testWidgets('shows the play icon when the music is paused', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(
      env.bloc,
      MiniPlayer(currentTrack: makeTrack(), isPlaying: false),
    ));

    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(find.byIcon(Icons.pause), findsNothing);
  });

  testWidgets('shows the pause icon when the music is playing', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(
      env.bloc,
      MiniPlayer(currentTrack: makeTrack(), isPlaying: true),
    ));
    await startPlaying(env, tester);

    expect(find.byIcon(Icons.pause), findsOneWidget);
  });

  testWidgets('the play button pauses the music', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(
      env.bloc,
      MiniPlayer(currentTrack: makeTrack(), isPlaying: true),
    ));
    await startPlaying(env, tester);

    await tester.tap(find.byIcon(Icons.pause));
    await settle(tester);

    expect(env.bloc.state, isA<AudioPlayerPaused>());
  });

  testWidgets('the pause button resumes the music', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(
      env.bloc,
      MiniPlayer(currentTrack: makeTrack(), isPlaying: false),
    ));
    await startPlaying(env, tester);
    final paused = env.bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
    env.bloc.add(const PauseTrackEvent());
    await paused;
    await tester.pump();

    await tester.tap(find.byIcon(Icons.play_arrow));
    await settle(tester);

    expect(env.bloc.state, isA<AudioPlayerPlaying>());
  });

  testWidgets('the skip buttons reach the repository', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(
      env.bloc,
      MiniPlayer(currentTrack: makeTrack(), isPlaying: false),
    ));

    await tester.tap(find.byIcon(Icons.skip_next));
    await tester.tap(find.byIcon(Icons.skip_previous));
    await settle(tester);

    verify(() => env.repository.seekToNext()).called(1);
    verify(() => env.repository.seekToPrevious()).called(1);
  });
}
