import 'dart:async';

import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/presentation/pages/folders_page.dart';
import 'package:audio_player_simple/presentation/pages/track_list_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

class _MockAudioPlayerBloc extends Mock implements AudioPlayerBloc {}

void main() {
  setUpAll(registerFallbacks);

  Widget wrap(AudioPlayerBloc bloc, Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: bloc),
        BlocProvider<SettingsCubit>.value(value: makeSettings()),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('lists the folders', (tester) async {
    final env = await initBloc(
      tracks: [
        makeTrack(id: '1', path: '/music/a.mp3'),
        makeTrack(id: '2', path: '/music/b.mp3'),
        makeTrack(id: '3', path: '/downloads/c.mp3'),
      ],
    );

    await tester.pumpWidget(wrap(env.bloc, const FoldersPage()));
    await settle(tester);

    expect(find.text('music'), findsOneWidget);
    expect(find.text('downloads'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no folders',
      (tester) async {
    final env = await initBloc();

    await tester.pumpWidget(wrap(env.bloc, const FoldersPage()));
    await settle(tester);

    expect(find.text('No folders found'), findsOneWidget);
  });

  testWidgets('shows loading while library is loading with no tracks',
      (tester) async {
    final bloc = _MockAudioPlayerBloc();
    when(() => bloc.state).thenReturn(const AudioPlayerLoading());
    when(() => bloc.stream)
        .thenAnswer((_) => const Stream<AudioPlayerState>.empty());
    when(() => bloc.availableTracks).thenReturn(const []);
    when(() => bloc.close()).thenAnswer((_) async {});

    await tester.pumpWidget(wrap(bloc, const FoldersPage()));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows error message when no tracks and state is error',
      (tester) async {
    final bloc = _MockAudioPlayerBloc();
    when(() => bloc.state).thenReturn(const AudioPlayerError('boom'));
    when(() => bloc.stream)
        .thenAnswer((_) => const Stream<AudioPlayerState>.empty());
    when(() => bloc.availableTracks).thenReturn(const []);
    when(() => bloc.close()).thenAnswer((_) async {});

    await tester.pumpWidget(wrap(bloc, const FoldersPage()));

    expect(find.text('boom'), findsOneWidget);
  });

  testWidgets('shows not-loaded message when no tracks and not ready',
      (tester) async {
    final bloc = _MockAudioPlayerBloc();
    when(() => bloc.state).thenReturn(const AudioPlayerInitial());
    when(() => bloc.stream)
        .thenAnswer((_) => const Stream<AudioPlayerState>.empty());
    when(() => bloc.availableTracks).thenReturn(const []);
    when(() => bloc.close()).thenAnswer((_) async {});

    await tester.pumpWidget(wrap(bloc, const FoldersPage()));

    expect(find.text('Library not loaded yet'), findsOneWidget);
  });

  testWidgets('opening a folder shows its tracks', (tester) async {
    final env = await initBloc(
      tracks: [
        makeTrack(id: '1', path: '/music/a.mp3'),
        makeTrack(id: '2', path: '/music/b.mp3'),
      ],
    );

    await tester.pumpWidget(wrap(env.bloc, const FoldersPage()));
    await settle(tester);

    await tester.tap(find.text('music'));
    await pumpModal(tester);

    expect(find.byType(TrackListPage), findsOneWidget);
  });

  testWidgets('pull to refresh dispatches initialize and waits for ready',
      (tester) async {
    final env = await initBloc(
      tracks: [makeTrack(id: '1', path: '/music/a.mp3')],
    );

    await tester.pumpWidget(wrap(env.bloc, const FoldersPage()));
    await settle(tester);

    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    // Re-scan completed without error and folders still shown.
    expect(find.text('music'), findsOneWidget);
  });
}
