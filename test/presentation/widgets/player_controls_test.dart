import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/widgets/player_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

import '../../helpers/test_helpers.dart';

void main() {
  setUpAll(registerFallbacks);

  Widget wrap(AudioPlayerBloc bloc, Widget child, {double width = 800}) {
    return BlocProvider<AudioPlayerBloc>.value(
      value: bloc,
      child: MaterialApp(
        home: Scaffold(body: SizedBox(width: width, child: child)),
      ),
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

  testWidgets('the shuffle button turns shuffle on', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(env.bloc, const PlayerControls()));
    await startPlaying(env, tester);

    await tester.tap(find.byIcon(Icons.shuffle));
    await settle(tester);

    expect((env.bloc.state as AudioPlayerPaused).isShuffleEnabled, isTrue);
  });

  testWidgets('the repeat button turns repeat on', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(env.bloc, const PlayerControls()));
    await startPlaying(env, tester);

    await tester.tap(find.byIcon(Icons.repeat));
    await settle(tester);

    expect((env.bloc.state as AudioPlayerPaused).loopMode, LoopMode.all);
  });

  testWidgets('the repeat button follows the repeat mode it is given',
      (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(
        wrap(env.bloc, const PlayerControls(repeatMode: 1)));
    await startPlaying(env, tester);

    await tester.tap(find.byIcon(Icons.repeat));
    await settle(tester);

    expect((env.bloc.state as AudioPlayerPaused).loopMode, LoopMode.one);
  });

  testWidgets('the play button pauses the music', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(env.bloc, const PlayerControls()));
    await startPlaying(env, tester);

    await tester.tap(find.byIcon(Icons.pause));
    await settle(tester);

    expect(env.bloc.state, isA<AudioPlayerPaused>());
  });

  testWidgets('the play button resumes the music', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(wrap(env.bloc, const PlayerControls()));
    await startPlaying(env, tester);
    final paused = env.bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
    env.bloc.add(const PauseTrackEvent());
    await paused;
    await tester.pump();

    await tester.tap(find.byIcon(Icons.play_arrow));
    await settle(tester);

    expect(env.bloc.state, isA<AudioPlayerPlaying>());
  });

  testWidgets('skip previous and next buttons dispatch events', (tester) async {
    final env = await initBloc(tracks: [makeTrack(), makeTrack(id: '2', path: '/m/b.mp3')]);

    await tester.pumpWidget(wrap(env.bloc, const PlayerControls()));
    await startPlaying(env, tester);

    await tester.tap(find.byIcon(Icons.skip_previous));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.skip_next));
    await settle(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('repeat mode 2 shows repeat_one icon', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(
        wrap(env.bloc, const PlayerControls(repeatMode: 2)));
    await tester.pump();

    expect(find.byIcon(Icons.repeat_one), findsOneWidget);
  });

  testWidgets('the controls fit a narrow screen without overflowing',
      (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);

    await tester.pumpWidget(
        wrap(env.bloc, const PlayerControls(), width: 320));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.repeat), findsOneWidget);
  });
}
