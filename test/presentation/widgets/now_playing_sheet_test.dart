import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/widgets/now_playing_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

void main() {
  setUpAll(registerFallbacks);

  Widget wrap(AudioPlayerBloc bloc, Widget child, {ThemeData? theme}) {
    return BlocProvider<AudioPlayerBloc>.value(
      value: bloc,
      child: MaterialApp(
        theme: theme,
        home: Scaffold(body: child),
      ),
    );
  }

  Future<void> openSheet(
    ({MockAudioRepository repository, AudioPlayerBloc bloc}) env,
    WidgetTester tester, {
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(wrap(
      env.bloc,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => openNowPlayingSheet(
            context,
            makeTrack(title: 'Zebra', artist: 'Band'),
            true,
          ),
          child: const Text('open'),
        ),
      ),
      theme: theme,
    ));
    await tester.tap(find.text('open'));
    await pumpModal(tester);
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

  testWidgets('shows the current track', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    await openSheet(env, tester);

    expect(find.text('Zebra'), findsOneWidget);
    expect(find.textContaining('Band'), findsOneWidget);
  });

  testWidgets('the slider seeks', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    await openSheet(env, tester);

    await tester.drag(find.byType(Slider), const Offset(120, 0));
    await settle(tester);

    // One drag, one platform seek (not one per pixel).
    verify(() => env.repository.seek(any())).called(1);
  });

  testWidgets('shows the dragged position until the drag ends',
      (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    when(() => env.repository.durationStream)
        .thenAnswer((_) => Stream.value(const Duration(minutes: 3)));
    when(() => env.repository.positionStream)
        .thenAnswer((_) => Stream.value(Duration.zero));
    await openSheet(env, tester);
    await tester.pump();

    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(Slider)));
    await tester.pump();
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();

    // The drag value is rendered locally before the platform seek happens.
    expect(find.text('3:00'), findsOneWidget);
    expect(find.text('0:00'), findsNothing);

    await gesture.up();
    await settle(tester);
    verify(() => env.repository.seek(any())).called(1);
  });

  testWidgets('the shuffle button turns shuffle on', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    await openSheet(env, tester);
    await startPlaying(env, tester);

    await tester.ensureVisible(find.byIcon(Icons.shuffle));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.shuffle));
    await settle(tester);

    expect((env.bloc.state as AudioPlayerPaused).isShuffleEnabled, isTrue);
  });

  testWidgets('the repeat button turns repeat on', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    await openSheet(env, tester);
    await startPlaying(env, tester);

    await tester.ensureVisible(find.byIcon(Icons.repeat));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.repeat));
    await settle(tester);

    expect((env.bloc.state as AudioPlayerPaused).loopMode, LoopMode.all);
  });

  testWidgets('shows in dark theme and with known duration', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    when(() => env.repository.durationStream)
        .thenAnswer((_) => Stream.value(const Duration(minutes: 3)));
    await openSheet(env, tester, theme: ThemeData.dark());
    await tester.pump();

    expect(find.text('Zebra'), findsOneWidget);
  });
}
