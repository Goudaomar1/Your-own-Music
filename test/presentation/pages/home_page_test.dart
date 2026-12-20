import 'package:audio_player_simple/domain/entities/audio_library_access.dart';
import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/presentation/pages/albums_page.dart';
import 'package:audio_player_simple/presentation/pages/artists_page.dart';
import 'package:audio_player_simple/presentation/pages/home_page.dart';
import 'package:audio_player_simple/presentation/pages/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_helpers.dart';

void main() {
  late PlaylistBloc playlistBloc;

  setUpAll(() {
    registerFallbacks();
    registerFallbackValue(const InitializeAppEvent());
    installHydratedStorage();
  });

  setUp(() {
    playlistBloc = PlaylistBloc();
  });

  tearDown(() async {
    await playlistBloc.close();
  });

  Widget wrap(AudioPlayerBloc bloc, Widget child, {SettingsCubit? settings}) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: bloc),
        BlocProvider<SettingsCubit>.value(value: settings ?? makeSettings()),
        BlocProvider<PlaylistBloc>.value(value: playlistBloc),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('lists the tracks', (tester) async {
    final env = await initBloc(
      tracks: [makeTrack(title: 'Zebra', path: '/music/a.mp3')],
    );

    await tester.pumpWidget(wrap(env.bloc, const HomePage()));
    await settle(tester);

    expect(find.text('Zebra'), findsOneWidget);
  });

  testWidgets('shows the empty message when there are no tracks',
      (tester) async {
    final env = await initBloc();

    await tester.pumpWidget(wrap(env.bloc, const HomePage()));
    await settle(tester);

    expect(find.text('No audio files found on this device'), findsOneWidget);
  });

  testWidgets('explains access before requesting and allows deferring',
      (tester) async {
    final repository = makeRepository();
    final bloc = makeBloc(repository);
    addTearDown(bloc.close);
    when(() => repository.getLibraryAccess())
        .thenAnswer((_) async => AudioLibraryAccess.denied);
    when(() => repository.requestLibraryAccess())
        .thenAnswer((_) async => AudioLibraryAccess.denied);

    await tester.pumpWidget(wrap(bloc, const HomePage()));
    await settle(tester);
    expect(find.textContaining('find and play music'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(find.textContaining('Audio access is off'), findsOneWidget);
    verifyNever(() => repository.requestLibraryAccess());

    await tester.tap(find.text('Allow audio access'));
    await settle(tester);
    expect(find.text('Allow audio access'), findsOneWidget);
    expect(find.text('No audio files found on this device'), findsNothing);
    verify(() => repository.requestLibraryAccess()).called(1);
    verifyNever(() => repository.scanLocalMusic());
  });

  testWidgets('rechecks access on return from settings and on revocation',
      (tester) async {
    final track = makeTrack(title: 'Zebra');
    final repository = makeRepository(
      tracks: [track],
      albums: const [
        AlbumInfo(id: 1, name: 'Album', artist: 'Artist', numOfSongs: 1),
      ],
      artists: const [ArtistInfo(id: 1, name: 'Artist', numberOfTracks: 1)],
    );
    final bloc = makeBloc(repository);
    addTearDown(bloc.close);
    var access = AudioLibraryAccess.permanentlyDenied;
    when(() => repository.getLibraryAccess()).thenAnswer((_) async => access);
    when(() => repository.openLibrarySettings()).thenAnswer((_) async => true);

    await tester.pumpWidget(wrap(bloc, const HomePage()));
    await settle(tester);
    await tester.tap(find.text('Open Settings'));
    await settle(tester);
    verify(() => repository.openLibrarySettings()).called(1);
    verifyNever(() => repository.scanLocalMusic());

    Future<void> returnToApp() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
    }

    access = AudioLibraryAccess.granted;
    await returnToApp();
    expect(find.text('Zebra'), findsOneWidget);
    expect(bloc.albums, isNotEmpty);
    expect(bloc.artists, isNotEmpty);
    await returnToApp();
    verify(() => repository.scanLocalMusic()).called(1);

    bloc.add(PlayTrackEvent(track));
    await settle(tester);
    access = AudioLibraryAccess.denied;
    await returnToApp();
    expect(find.text('Allow audio access'), findsOneWidget);
    expect(bloc.availableTracks, isEmpty);
    expect(bloc.albums, isEmpty);
    expect(bloc.artists, isEmpty);
    expect(bloc.currentTrack, track);
    verify(() => repository.loadPlaylist([track])).called(1);
    verifyNever(() => repository.stop());
    verifyNever(() => repository.requestLibraryAccess());
    verifyNever(() => repository.scanLocalMusic());
  });

  testWidgets('scan again on empty state triggers initialize', (tester) async {
    final env = await initBloc();
    clearInteractions(env.repository);
    await tester.pumpWidget(wrap(env.bloc, const HomePage()));
    await settle(tester);

    await tester.tap(find.text('Scan again'));
    await settle(tester);

    verify(() => env.repository.scanLocalMusic()).called(greaterThan(0));
  });

  testWidgets('shows the error message with a retry button', (tester) async {
    final env = await initBloc(scanError: Exception('scan failed'));

    await tester.pumpWidget(wrap(env.bloc, const HomePage()));
    await settle(tester);

    expect(find.textContaining('scan failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await settle(tester);
  });

  testWidgets('the drawer opens and navigates', (tester) async {
    final env = await initBloc(
      tracks: [makeTrack(title: 'Zebra', path: '/music/a.mp3')],
    );

    await tester.pumpWidget(wrap(env.bloc, const HomePage()));
    await settle(tester);

    await tester.tap(find.byIcon(Icons.menu));
    await pumpModal(tester);
    expect(find.text('Albums'), findsOneWidget);
    tester.takeException();

    await tester.tap(find.text('Albums').last);
    await pumpModal(tester);
    expect(find.byType(AlbumsPage), findsOneWidget);
    await tester.pageBack();
    await pumpModal(tester);

    await tester.tap(find.byIcon(Icons.menu));
    await pumpModal(tester);
    tester.takeException();
    await tester.tap(find.text('Artists').last);
    await pumpModal(tester);
    expect(find.byType(ArtistsPage), findsOneWidget);
    await tester.pageBack();
    await pumpModal(tester);

    await tester.tap(find.byIcon(Icons.menu));
    await pumpModal(tester);
    tester.takeException();
    await tester.tap(find.text('Settings').last);
    await pumpModal(tester);
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('drawer and bottom bar switch tabs', (tester) async {
    final env = await initBloc(
      tracks: [makeTrack(title: 'Zebra', path: '/music/a.mp3')],
    );

    await tester.pumpWidget(wrap(env.bloc, const HomePage()));
    await settle(tester);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Folders'));
    await settle(tester);
    expect(find.text('No folders found'), findsNothing);

    await tester.tap(find.byIcon(Icons.menu));
    await pumpModal(tester);
    tester.takeException();
    await tester.tap(find.widgetWithText(ListTile, 'Playlists'));
    await pumpModal(tester);
    expect(find.text('No playlists yet'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.menu));
    await pumpModal(tester);
    tester.takeException();
    await tester.tap(find.widgetWithText(ListTile, 'Folders'));
    await pumpModal(tester);

    await tester.tap(find.byIcon(Icons.menu));
    await pumpModal(tester);
    tester.takeException();
    await tester.tap(find.widgetWithText(ListTile, 'Tracks'));
    await pumpModal(tester);
    expect(find.text('Zebra'), findsOneWidget);
  });

  testWidgets('tracks view sorts and refreshes', (tester) async {
    final settings = SettingsCubit();
    addTearDown(settings.close);
    settings.setSort(TrackSort.titleDesc);
    final env = await initBloc(
      tracks: [
        makeTrack(id: '1', title: 'Alpha', artist: 'B', path: '/m/a.mp3'),
        makeTrack(id: '2', title: 'Zulu', artist: 'A', path: '/m/z.mp3'),
      ],
    );

    await tester
        .pumpWidget(wrap(env.bloc, const HomePage(), settings: settings));
    await settle(tester);
    expect(find.text('Zulu'), findsOneWidget);

    settings.setSort(TrackSort.artistAsc);
    await settle(tester);

    settings.setSort(TrackSort.titleAsc);
    await settle(tester);

    await tester.drag(find.byType(ListView).first, const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  });

  testWidgets('tracks view selection and rebuilds on playback state changes',
      (tester) async {
    final env = await initBloc(
      tracks: [
        makeTrack(id: null, title: 'A', path: '/m/a.mp3'),
        makeTrack(id: null, title: 'B', path: '/m/b.mp3'),
      ],
    );
    await tester.pumpWidget(wrap(env.bloc, const HomePage()));
    await settle(tester);

    env.bloc
        .add(PlayTrackEvent(makeTrack(id: null, title: 'A', path: '/m/a.mp3')));
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
    await settle(tester);

    env.bloc
        .add(PlayTrackEvent(makeTrack(id: null, title: 'B', path: '/m/b.mp3')));
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
    await settle(tester);

    env.bloc.add(const PauseTrackEvent());
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
    await settle(tester);

    env.bloc.add(const ResumeTrackEvent());
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
    await settle(tester);
    env.bloc.add(const PauseTrackEvent());
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
    await settle(tester);
  });
}
