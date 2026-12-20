import 'package:audio_player_simple/data/datasources/local_audio_datasource.dart';
import 'package:audio_player_simple/domain/entities/audio_library_access.dart';
import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/domain/repositories/audio_repository.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/services/audio_player_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

class MockAudioRepository extends Mock implements AudioRepository {}

class MockAudioPlayerService extends Mock implements AudioPlayerService {}

class MockLocalAudioDataSource extends Mock implements LocalAudioDataSource {}

class MockSettingsCubit extends Mock implements SettingsCubit {}

class MockHydratedStorage extends Mock implements HydratedStorage {}

class MockAudioPlayer extends Mock implements AudioPlayer {}

class MockAudioSession extends Mock implements AudioSession {}

class MockAudioPlayerBloc extends Mock implements AudioPlayerBloc {}

class MockPlaylistBloc extends Mock implements PlaylistBloc {}

/// A repository with every member stubbed, ready for a widget test.
MockAudioRepository makeRepository({
  List<Track> tracks = const <Track>[],
  List<AlbumInfo> albums = const <AlbumInfo>[],
  List<ArtistInfo> artists = const <ArtistInfo>[],
  Track? currentTrack,
  bool shuffleEnabled = false,
  LoopMode loopMode = LoopMode.off,
}) {
  final repository = MockAudioRepository();
  when(() => repository.getLibraryAccess())
      .thenAnswer((_) async => AudioLibraryAccess.granted);
  when(() => repository.scanLocalMusic()).thenAnswer((_) async => tracks);
  when(() => repository.scanAlbums()).thenAnswer((_) async => albums);
  when(() => repository.scanArtists()).thenAnswer((_) async => artists);
  when(() => repository.playerStateStream)
      .thenAnswer((_) => const Stream<PlayerState>.empty());
  when(() => repository.currentIndexStream)
      .thenAnswer((_) => const Stream<int?>.empty());
  when(() => repository.shuffleModeEnabledStream)
      .thenAnswer((_) => const Stream<bool>.empty());
  when(() => repository.positionStream)
      .thenAnswer((_) => const Stream<Duration>.empty());
  when(() => repository.durationStream)
      .thenAnswer((_) => const Stream<Duration?>.empty());
  when(() => repository.currentTrack).thenReturn(currentTrack);
  when(() => repository.isShuffleEnabled).thenReturn(shuffleEnabled);
  when(() => repository.loopMode).thenReturn(loopMode);
  when(() => repository.audioPlayer).thenReturn(null);
  when(() => repository.playTrack(any())).thenAnswer((_) async {});
  when(() => repository.prepareTrack(any(), any())).thenAnswer((_) async {});
  when(() => repository.loadPlaylist(any())).thenAnswer((_) async {});
  when(() => repository.play()).thenAnswer((_) async {});
  when(() => repository.pause()).thenAnswer((_) async {});
  when(() => repository.seek(any())).thenAnswer((_) async {});
  when(() => repository.setVolume(any())).thenAnswer((_) async {});
  when(() => repository.seekToNext()).thenAnswer((_) async {});
  when(() => repository.seekToPrevious()).thenAnswer((_) async {});
  when(() => repository.setShuffleMode(any())).thenAnswer((_) async {});
  when(() => repository.setLoopMode(any())).thenAnswer((_) async {});
  when(() => repository.stop()).thenAnswer((_) async {});
  when(() => repository.cacheArtwork(any())).thenAnswer((_) async {});
  return repository;
}

/// A settings cubit with a fixed state, ready for a widget test.
MockSettingsCubit makeSettings([AppSettings settings = const AppSettings()]) {
  final cubit = MockSettingsCubit();
  when(() => cubit.state).thenReturn(settings);
  when(() => cubit.stream).thenAnswer((_) => const Stream<AppSettings>.empty());
  when(() => cubit.close()).thenAnswer((_) async {});
  return cubit;
}

/// A bloc that records the events it is given.
MockAudioPlayerBloc makeMockBloc([AudioPlayerState? state]) {
  final bloc = MockAudioPlayerBloc();
  when(() => bloc.state).thenReturn(state ?? const AudioPlayerInitial());
  when(() => bloc.stream)
      .thenAnswer((_) => const Stream<AudioPlayerState>.empty());
  return bloc;
}

/// A real bloc wired to a mock repository, for widget tests.
AudioPlayerBloc makeBloc(
  MockAudioRepository repository, {
  MockSettingsCubit? settings,
}) {
  return AudioPlayerBloc(
    repository: repository,
    settings: settings ?? makeSettings(),
  );
}

/// Adds an event to the playlist bloc and waits for the state it produces.
///
/// The bloc's stream is broadcast, so the subscription has to exist before the
/// event is added — otherwise the state is missed and the wait never ends.
Future<void> addAndWait(
  PlaylistBloc bloc,
  PlaylistEvent event, {
  bool Function(PlaylistLoaded)? where,
}) async {
  final done = bloc.stream.firstWhere(
    (s) => s is PlaylistLoaded && (where == null || where(s)),
  );
  bloc.add(event);
  await done;
}

/// Builds a bloc and loads the library.
///
/// Call this **inside the test body**, not in `setUp`: a bloc created in
/// `setUp` binds its awaits to the real async zone, and the widget test's
/// fake clock never advances them.
Future<({MockAudioRepository repository, AudioPlayerBloc bloc})> initBloc({
  List<Track> tracks = const [],
  List<AlbumInfo> albums = const [],
  List<ArtistInfo> artists = const [],
  Object? scanError,
}) async {
  final repository = makeRepository(
    tracks: tracks,
    albums: albums,
    artists: artists,
  );
  final bloc = makeBloc(repository);
  if (scanError != null) {
    when(() => repository.scanLocalMusic()).thenThrow(scanError);
  }
  // The stream is broadcast: subscribe before the event, or the state that
  // the event produces is missed.
  final done = bloc.stream.firstWhere(
    (s) => scanError != null ? s is AudioPlayerError : s is AudioPlayerReady,
  );
  bloc.add(const InitializeAppEvent());
  await done;
  return (repository: repository, bloc: bloc);
}

/// Lets the bloc finish the work it started after an `await`.
///
/// The widget test runs in a fake async zone, so the microtask queue has to be
/// drained explicitly — pumping frames alone is not enough for a handler that
/// awaits more than once.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Pumps a route or sheet transition to the end, without waiting for an
/// infinite animation (a spinner would make `pumpAndSettle` hang).
Future<void> pumpModal(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

/// Answers the artwork plugin channel so the album and artist grids render.
void mockArtworkChannel() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('com.lucasjosino.on_audio_query'),
    (call) async => null,
  );
}

/// mocktail needs a value for `any()` on a non-nullable type.
void registerFallbacks() {
  registerFallbackValue('');
  registerFallbackValue(0);
  registerFallbackValue(0.0);
  registerFallbackValue(false);
  registerFallbackValue(Duration.zero);
  registerFallbackValue(<String>[]);
  registerFallbackValue(<Track>[]);
  registerFallbackValue(makeTrack());
  registerFallbackValue(LoopMode.off);
  registerFallbackValue(AudioSource.uri(Uri.file('/fallback.mp3')));
}

/// Gives `HydratedBloc` an in-memory storage so cubits can be created.
void installHydratedStorage() {
  final storage = MockHydratedStorage();
  when(() => storage.read(any())).thenAnswer((_) async => null);
  when(() => storage.write(any(), any())).thenAnswer((_) async {});
  when(() => storage.delete(any())).thenAnswer((_) async {});
  HydratedBloc.storage = storage;
}

Track makeTrack({
  String? id = '1',
  String? title = 'Song',
  String? artist = 'Artist',
  String? album = 'Album',
  int? albumId = 10,
  int? artistId = 20,
  String? path = '/music/song.mp3',
  Duration? duration = const Duration(minutes: 3),
  int? artworkId = 1,
  bool? isDownloaded = true,
  int? sizeBytes = 1024,
  String sizeFormatted = '1.00 KB',
}) {
  return Track(
    id: id,
    title: title,
    artist: artist,
    album: album,
    albumId: albumId,
    artistId: artistId,
    path: path,
    duration: duration,
    artworkId: artworkId,
    isDownloaded: isDownloaded,
    sizeBytes: sizeBytes,
    sizeFormatted: sizeFormatted,
  );
}

/// Wraps a widget in the blocs the pages read from.
Widget wrapWithBlocs({
  required Widget child,
  required AudioPlayerBloc audioBloc,
  required SettingsCubit settingsCubit,
  PlaylistBloc? playlistBloc,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<AudioPlayerBloc>.value(value: audioBloc),
      BlocProvider<SettingsCubit>.value(value: settingsCubit),
      if (playlistBloc != null)
        BlocProvider<PlaylistBloc>.value(value: playlistBloc),
    ],
    child: MaterialApp(home: child),
  );
}
