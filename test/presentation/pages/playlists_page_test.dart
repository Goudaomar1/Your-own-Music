import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/presentation/pages/playlist_detail_page.dart';
import 'package:audio_player_simple/presentation/pages/playlists_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_helpers.dart';

void main() {
  setUpAll(() {
    registerFallbacks();
    installHydratedStorage();
  });

  Future<({AudioPlayerBloc audioBloc, SettingsCubit settings})> deps() async {
    final env = await initBloc();
    return (audioBloc: env.bloc, settings: makeSettings());
  }

  Widget wrap(
    PlaylistBloc bloc,
    Widget child, {
    AudioPlayerBloc? audioBloc,
    SettingsCubit? settings,
  }) {
    final providers = <BlocProvider>[
      BlocProvider<PlaylistBloc>.value(value: bloc),
    ];
    if (audioBloc != null) {
      providers.add(BlocProvider<AudioPlayerBloc>.value(value: audioBloc));
    }
    if (settings != null) {
      providers.add(BlocProvider<SettingsCubit>.value(value: settings));
    }
    return MultiBlocProvider(
      providers: providers,
      child: MaterialApp(home: child),
    );
  }

  testWidgets('shows the empty state', (tester) async {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    await tester.pumpWidget(wrap(bloc, const PlaylistsPage()));
    await settle(tester);

    expect(find.text('No playlists yet'), findsOneWidget);
  });

  testWidgets('creates a playlist via button and submit, cancel works',
      (tester) async {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    await tester.pumpWidget(wrap(bloc, const PlaylistsPage()));
    await settle(tester);

    await tester.tap(find.text('New playlist'));
    await pumpModal(tester);
    await tester.enterText(find.byType(TextField), 'Road trip');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpModal(tester);
    expect((bloc.state as PlaylistLoaded).playlists.single.name, 'Road trip');

    await tester.tap(find.text('New playlist'));
    await pumpModal(tester);
    await tester.enterText(find.byType(TextField), 'Gym');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await pumpModal(tester);

    await tester.tap(find.text('New playlist'));
    await pumpModal(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await pumpModal(tester);
    expect((bloc.state as PlaylistLoaded).playlists.length, 2);
  });

  testWidgets('deletes a playlist', (tester) async {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    bloc.add(const CreatePlaylistEvent('Road trip'));
    await bloc.stream.firstWhere((s) => s is PlaylistLoaded);

    await tester.pumpWidget(wrap(bloc, const PlaylistsPage()));
    await settle(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await pumpModal(tester);
    await tester.tap(find.text('Delete'));
    await pumpModal(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await pumpModal(tester);

    expect((bloc.state as PlaylistLoaded).playlists, isEmpty);
  });

  testWidgets('rename cancel and submit paths work', (tester) async {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    bloc.add(const CreatePlaylistEvent('Road trip'));
    await bloc.stream.firstWhere((s) => s is PlaylistLoaded);

    await tester.pumpWidget(wrap(bloc, const PlaylistsPage()));
    await settle(tester);

    await tester.longPress(find.text('Road trip'));
    await pumpModal(tester);
    await tester.tap(find.text('Rename'));
    await pumpModal(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await pumpModal(tester);
    expect(find.text('Road trip'), findsOneWidget);

    await tester.longPress(find.text('Road trip'));
    await pumpModal(tester);
    await tester.tap(find.text('Rename'));
    await pumpModal(tester);
    await tester.enterText(find.byType(TextField), 'Trip');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpModal(tester);
    await settle(tester);

    expect((bloc.state as PlaylistLoaded).playlists.single.name, 'Trip');
  });

  testWidgets('rename via Save button works', (tester) async {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    bloc.add(const CreatePlaylistEvent('Gym'));
    await bloc.stream.firstWhere((s) => s is PlaylistLoaded);

    await tester.pumpWidget(wrap(bloc, const PlaylistsPage()));
    await settle(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await pumpModal(tester);
    await tester.tap(find.text('Rename'));
    await pumpModal(tester);
    await tester.enterText(find.byType(TextField), 'Work');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await pumpModal(tester);
    await settle(tester);

    expect((bloc.state as PlaylistLoaded).playlists.single.name, 'Work');
  });

  testWidgets('opens playlist detail on tap and delete cancel works',
      (tester) async {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    final d = await deps();
    addTearDown(d.audioBloc.close);
    bloc.add(const CreatePlaylistEvent('Road trip'));
    await bloc.stream.firstWhere((s) => s is PlaylistLoaded);

    await tester.pumpWidget(wrap(
      bloc,
      const PlaylistsPage(),
      audioBloc: d.audioBloc,
      settings: d.settings,
    ));
    await settle(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await pumpModal(tester);
    await tester.tap(find.text('Delete'));
    await pumpModal(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await pumpModal(tester);
    expect((bloc.state as PlaylistLoaded).playlists, isNotEmpty);

    await tester.tap(find.text('Road trip'));
    await pumpModal(tester);
    expect(find.byType(PlaylistDetailPage), findsOneWidget);
  });

  testWidgets('pull to refresh reloads playlists', (tester) async {
    final bloc = PlaylistBloc();
    addTearDown(bloc.close);
    bloc.add(const CreatePlaylistEvent('Road trip'));
    await bloc.stream.firstWhere((s) => s is PlaylistLoaded);

    await tester.pumpWidget(wrap(bloc, const PlaylistsPage()));
    await settle(tester);

    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();

    expect(find.text('Road trip'), findsOneWidget);
  });

  test('resolvePlaylistTracks maps ids to library tracks', () {
    const a = Track(id: '1', path: '/a.mp3');
    const b = Track(id: '2', path: '/b.mp3');
    final result = resolvePlaylistTracks(['2', 'x', '1'], [a, b]);
    expect(result, [b, a]);
  });
}
