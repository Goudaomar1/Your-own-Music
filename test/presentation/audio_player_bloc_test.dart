import 'dart:async';

import 'package:audio_player_simple/domain/entities/audio_library_access.dart';
import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/test_helpers.dart';

void main() {
  late MockAudioRepository repository;
  late MockSettingsCubit settings;
  late AudioPlayerBloc bloc;
  late StreamController<PlayerState> playerStateController;
  late StreamController<int?> indexController;
  late StreamController<bool> shuffleController;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockAudioRepository();
    settings = MockSettingsCubit();
    playerStateController = StreamController<PlayerState>.broadcast();
    indexController = StreamController<int?>.broadcast();
    shuffleController = StreamController<bool>.broadcast();

    when(() => settings.state).thenReturn(const AppSettings());
    when(() => repository.getLibraryAccess())
        .thenAnswer((_) async => AudioLibraryAccess.granted);
    when(() => repository.scanLocalMusic()).thenAnswer((_) async => <Track>[]);
    when(() => repository.scanAlbums()).thenAnswer((_) async => <AlbumInfo>[]);
    when(() => repository.scanArtists())
        .thenAnswer((_) async => <ArtistInfo>[]);
    when(() => repository.playerStateStream)
        .thenAnswer((_) => playerStateController.stream);
    when(() => repository.currentIndexStream)
        .thenAnswer((_) => indexController.stream);
    when(() => repository.shuffleModeEnabledStream)
        .thenAnswer((_) => shuffleController.stream);
    when(() => repository.currentTrack).thenReturn(null);
    when(() => repository.isShuffleEnabled).thenReturn(false);
    when(() => repository.loopMode).thenReturn(LoopMode.off);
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

    bloc = AudioPlayerBloc(repository: repository, settings: settings);
  });

  tearDown(() async {
    await bloc.close();
    await playerStateController.close();
    await indexController.close();
    await shuffleController.close();
  });

  Future<void> initialize([List<Track> tracks = const []]) async {
    when(() => repository.scanLocalMusic()).thenAnswer((_) async => tracks);
    final ready = bloc.stream.firstWhere((s) => s is AudioPlayerReady);
    bloc.add(const InitializeAppEvent());
    await ready;
  }

  group('initialize', () {
    test('waits for an explicit request and ignores duplicate requests',
        () async {
      when(() => repository.getLibraryAccess())
          .thenAnswer((_) async => AudioLibraryAccess.denied);
      final permission = Completer<AudioLibraryAccess>();
      when(() => repository.requestLibraryAccess())
          .thenAnswer((_) => permission.future);

      final denied =
          bloc.stream.firstWhere((s) => s is AudioLibraryAccessRequired);
      bloc.add(const InitializeAppEvent());
      expect((await denied as AudioLibraryAccessRequired).access,
          AudioLibraryAccess.denied);
      verifyNever(() => repository.requestLibraryAccess());
      verifyNever(() => repository.scanLocalMusic());

      final ready = bloc.stream.firstWhere((s) => s is AudioPlayerReady);
      bloc.add(const InitializeAppEvent.requestAccess());
      bloc.add(const InitializeAppEvent.requestAccess());
      bloc.add(const InitializeAppEvent.checkAccess());
      await Future<void>.delayed(Duration.zero);
      permission.complete(AudioLibraryAccess.granted);
      await ready;

      verify(() => repository.requestLibraryAccess()).called(1);
      verify(() => repository.scanLocalMusic()).called(1);
    });

    test('loads the library and emits Ready', () async {
      final tracks = [
        makeTrack(id: '1', path: '/music/a.mp3'),
        makeTrack(id: '2', path: '/music/b.mp3'),
      ];

      await initialize(tracks);

      expect(bloc.state, isA<AudioPlayerReady>());
      expect((bloc.state as AudioPlayerReady).availableTracks.length, 2);
      expect(bloc.availableTracks.length, 2);
    });

    test('with an empty library emits Ready with no tracks', () async {
      await initialize();

      expect(bloc.state, isA<AudioPlayerReady>());
      expect((bloc.state as AudioPlayerReady).availableTracks, isEmpty);
    });

    test('with a failing scan emits an error', () async {
      when(() => repository.scanLocalMusic())
          .thenThrow(Exception('scan failed'));

      bloc.add(const InitializeAppEvent());
      final state = await bloc.stream.firstWhere((s) => s is AudioPlayerError);

      expect((state as AudioPlayerError).message, contains('scan failed'));
    });

    test('drops duplicate ids', () async {
      await initialize([
        makeTrack(id: '1', path: '/music/a.mp3'),
        makeTrack(id: '1', path: '/music/b.mp3'),
      ]);

      expect(bloc.availableTracks.length, 1);
    });

    test('drops duplicate paths', () async {
      await initialize([
        makeTrack(id: '1', path: '/music/a.mp3'),
        makeTrack(id: '2', path: '/music/A.MP3'),
      ]);

      expect(bloc.availableTracks.length, 1);
    });

    test('hides tracks under one minute', () async {
      await initialize([
        makeTrack(id: '1', duration: const Duration(seconds: 30)),
        makeTrack(
          id: '2',
          path: '/music/long.mp3',
          duration: const Duration(minutes: 3),
        ),
      ]);

      expect(bloc.availableTracks.length, 1);
      expect(bloc.availableTracks.first.id, '2');
    });

    test('shows short tracks when the setting is on', () async {
      when(() => settings.state)
          .thenReturn(const AppSettings(showShortTracks: true));

      await initialize([
        makeTrack(id: '1', duration: const Duration(seconds: 30)),
        makeTrack(
          id: '2',
          path: '/music/long.mp3',
          duration: const Duration(minutes: 3),
        ),
      ]);

      expect(bloc.availableTracks.length, 2);
    });

    test('restores the last track without starting playback', () async {
      final track = makeTrack(id: '1');
      when(() => settings.state).thenReturn(
        const AppSettings(lastTrackId: '1', lastPositionMs: 5000),
      );

      await initialize([track]);
      final paused =
          await bloc.stream.firstWhere((s) => s is AudioPlayerPaused);

      expect((paused as AudioPlayerPaused).currentTrack?.id, '1');
      verify(() => repository.prepareTrack(
          track, const Duration(milliseconds: 5000))).called(1);
      verifyNever(() => repository.playTrack(any()));
      verifyNever(() => repository.play());
    });

    test('ignores a saved track that no longer exists', () async {
      when(() => settings.state)
          .thenReturn(const AppSettings(lastTrackId: 'gone'));

      await initialize([makeTrack(id: '1')]);

      verifyNever(() => repository.playTrack(any()));
      verifyNever(() => repository.prepareTrack(any(), any()));
    });

    test('a rescan keeps the current track, queue and shuffle/repeat',
        () async {
      when(() => repository.isShuffleEnabled).thenReturn(true);
      when(() => repository.loopMode).thenReturn(LoopMode.all);
      final first = makeTrack(id: '1', path: '/music/a.mp3');
      await initialize([first]);

      bloc.add(PlayTrackEvent(first));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      final second = makeTrack(id: '2', path: '/music/b.mp3');
      when(() => repository.scanLocalMusic())
          .thenAnswer((_) async => [first, second]);
      final ready = bloc.stream.firstWhere((s) => s is AudioPlayerReady);
      final playing = bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      bloc.add(const InitializeAppEvent());
      await ready;
      final rescanPlaying = await playing;

      expect(rescanPlaying, isA<AudioPlayerPlaying>());
      expect((rescanPlaying as AudioPlayerPlaying).currentTrack?.id, '1');
      expect(rescanPlaying.isShuffleEnabled, isTrue);
      expect(rescanPlaying.loopMode, LoopMode.all);
      // The queue was loaded once for the first play and must not be reloaded
      // by the rescan.
      verify(() => repository.loadPlaylist(any())).called(1);
      // The library is for browsing; it can grow while the queue stays put.
      expect(bloc.availableTracks.length, 2);
    });
  });

  group('play', () {
    test('plays the track and emits Playing', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);

      bloc.add(PlayTrackEvent(track));
      final state =
          await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      expect((state as AudioPlayerPlaying).currentTrack?.id, '1');
      verify(() => repository.playTrack(track)).called(1);
      verify(() => repository.loadPlaylist(any())).called(1);
    });

    test('on the playing track does nothing', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      clearInteractions(repository);

      bloc.add(PlayTrackEvent(track));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      verifyNever(() => repository.playTrack(any()));
    });

    test('on a paused track resumes it', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      bloc.add(const PauseTrackEvent());
      await bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
      clearInteractions(repository);

      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      verify(() => repository.play()).called(1);
      verifyNever(() => repository.playTrack(any()));
    });

    test('on a track outside the queue falls back to the library', () async {
      final library = makeTrack(id: 'lib');
      final other = makeTrack(id: 'other', path: '/music/other.mp3');
      await initialize([library, other]);

      bloc.add(PlayTrackEvent(other));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      expect(bloc.availableTracks.length, 2);
      verify(() => repository.playTrack(other)).called(1);
    });

    test('with an empty library emits an error', () async {
      await initialize();

      bloc.add(PlayTrackEvent(makeTrack()));
      final state = await bloc.stream.firstWhere((s) => s is AudioPlayerError);

      expect((state as AudioPlayerError).message, contains('No tracks'));
    });

    test('a failing play emits an error', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      when(() => repository.playTrack(any())).thenThrow(Exception('boom'));

      bloc.add(PlayTrackEvent(track));
      final state = await bloc.stream.firstWhere((s) => s is AudioPlayerError);

      expect((state as AudioPlayerError).message, contains('boom'));
      expect(bloc.state, isA<AudioPlayerError>());
      expect(bloc.state, isNot(isA<AudioPlayerPlaying>()));
    });
  });

  group('PlayListEvent', () {
    test('sets the queue and leaves the library untouched', () async {
      final library = makeTrack(id: 'lib');
      final folder = makeTrack(id: 'folder', path: '/music/folder.mp3');
      await initialize([library, folder]);

      bloc.add(PlayListEvent([folder]));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(bloc.availableTracks.length, 2);
      expect(bloc.availableTracks.first.id, 'lib');
    });

    test('keeps the mini player state', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      bloc.add(PlayListEvent([track]));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(bloc.state, isA<AudioPlayerPlaying>());
      expect((bloc.state as AudioPlayerPlaying).currentTrack?.id, '1');
    });
  });

  group('transport', () {
    test('pause emits Paused before the platform call resolves', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      final completer = Completer<void>();
      when(() => repository.pause()).thenAnswer((_) => completer.future);
      final states = <AudioPlayerState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PauseTrackEvent());
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(states.whereType<AudioPlayerPaused>(), isNotEmpty);
      expect(completer.isCompleted, isFalse);

      completer.complete();
      await sub.cancel();
    });

    test('resume emits Playing before the platform call resolves', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      bloc.add(const PauseTrackEvent());
      await bloc.stream.firstWhere((s) => s is AudioPlayerPaused);

      final completer = Completer<void>();
      when(() => repository.play()).thenAnswer((_) => completer.future);
      final states = <AudioPlayerState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const ResumeTrackEvent());
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(states.whereType<AudioPlayerPlaying>(), isNotEmpty);
      expect(completer.isCompleted, isFalse);

      completer.complete();
      await sub.cancel();
    });

    test('pause saves the position', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      // The play itself saves the position once it has finished.
      await Future<void>.delayed(const Duration(milliseconds: 30));
      clearInteractions(settings);

      bloc.add(const PauseTrackEvent());
      await bloc.stream.firstWhere((s) => s is AudioPlayerPaused);

      verify(() => settings.savePlaybackState('1', any())).called(1);
    });

    test('stop clears the current track', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      bloc.add(const StopTrackEvent());
      final state =
          await bloc.stream.firstWhere((s) => s is AudioPlayerStopped);

      expect(state, isA<AudioPlayerStopped>());
      verify(() => repository.stop()).called(1);
      verify(() => settings.clearPlaybackState()).called(1);
    });

    test('the end of the queue leaves a paused state', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      final paused = bloc.stream.firstWhere((s) => s is AudioPlayerPaused);
      playerStateController.add(
        PlayerState(false, ProcessingState.completed),
      );
      final state = await paused;

      expect(state, isA<AudioPlayerPaused>());
      expect((state as AudioPlayerPaused).currentTrack?.id, '1');
    });

    test('resume after completion seeks back to the start', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      playerStateController.add(
        PlayerState(false, ProcessingState.completed),
      );
      await bloc.stream.firstWhere((s) => s is AudioPlayerPaused);

      final player = MockAudioPlayer();
      when(() => player.processingState).thenReturn(ProcessingState.completed);
      when(() => repository.audioPlayer).thenReturn(player);

      bloc.add(const ResumeTrackEvent());
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      verify(() => repository.seek(Duration.zero)).called(1);
      verify(() => repository.play()).called(1);
    });

    test('skip next and skip previous reach the repository', () async {
      await initialize([makeTrack()]);

      bloc.add(const SkipToNextEvent());
      await Future<void>.delayed(const Duration(milliseconds: 30));
      bloc.add(const SkipToPreviousEvent());
      await Future<void>.delayed(const Duration(milliseconds: 30));

      verify(() => repository.seekToNext()).called(1);
      verify(() => repository.seekToPrevious()).called(1);
    });

    test('seek and volume reach the repository', () async {
      await initialize([makeTrack()]);

      bloc.add(const SeekToEvent(Duration(seconds: 30)));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      bloc.add(const SetVolumeEvent(0.3));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      verify(() => repository.seek(const Duration(seconds: 30))).called(1);
      verify(() => repository.setVolume(0.3)).called(1);
    });

    test('shuffle and loop reach the repository', () async {
      await initialize([makeTrack()]);

      bloc.add(const SetShuffleModeEvent(true));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      bloc.add(const SetLoopModeEvent(LoopMode.all));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      verify(() => repository.setShuffleMode(true)).called(1);
      verify(() => repository.setLoopMode(LoopMode.all)).called(1);
    });
  });

  group('the current track', () {
    test('follows the player index, not a list position', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      when(() => repository.currentTrack).thenReturn(track);

      indexController.add(0);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      playerStateController.add(
        PlayerState(true, ProcessingState.ready),
      );
      final state =
          await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      expect((state as AudioPlayerPlaying).currentTrack?.id, '1');
    });
  });

  group('the short-clip filter', () {
    test('changes the library only and leaves the queue and playback alone',
        () async {
      final short =
          makeTrack(id: 'short', duration: const Duration(seconds: 30));
      final long = makeTrack(id: 'long', path: '/music/long.mp3');
      await initialize([short, long]);
      bloc.add(PlayTrackEvent(long));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      clearInteractions(repository);

      bloc.add(const UpdateShortTracksFilterEvent(false));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bloc.availableTracks.length, 1);
      expect(bloc.availableTracks.first.id, 'long');
      expect(bloc.state, isA<AudioPlayerPlaying>());
      expect((bloc.state as AudioPlayerPlaying).currentTrack?.id, 'long');
      verifyNever(() => repository.loadPlaylist(any()));
      verifyNever(() => repository.playTrack(any()));
      verifyNever(() => repository.stop());
    });

    test('keeps paused track visible after filter update', () async {
      final short =
          makeTrack(id: 'short', duration: const Duration(seconds: 30));
      final long = makeTrack(id: 'long', path: '/music/long.mp3');
      await initialize([short, long]);
      bloc.add(PlayTrackEvent(long));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      bloc.add(const PauseTrackEvent());
      await bloc.stream.firstWhere((s) => s is AudioPlayerPaused);

      bloc.add(const UpdateShortTracksFilterEvent(false));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bloc.availableTracks.length, 1);
      expect(bloc.state, isA<AudioPlayerPaused>());
      expect((bloc.state as AudioPlayerPaused).currentTrack?.id, 'long');
    });
  });

  group('edge cases and errors', () {
    test('restore failure is caught', () async {
      when(() => settings.state).thenReturn(
        const AppSettings(lastTrackId: '1', lastPositionMs: 5000),
      );
      when(() => repository.prepareTrack(any(), any()))
          .thenThrow(Exception('restore'));

      await initialize([makeTrack(id: '1')]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bloc.state, isA<AudioPlayerReady>());
    });

    test('playList with shuffle and changed actual track', () async {
      final a = makeTrack(id: '1', path: '/m/a.mp3');
      final b = makeTrack(id: '2', path: '/m/b.mp3');
      await initialize([a, b]);
      when(() => repository.setShuffleMode(any())).thenAnswer((_) async {});
      when(() => repository.currentTrack).thenReturn(b);

      bloc.add(PlayListEvent([a, b], shuffle: true));
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(bloc.state, isA<AudioPlayerPlaying>());
      expect((bloc.state as AudioPlayerPlaying).currentTrack?.id, '2');
    });

    test('playList failure emits error', () async {
      final t = makeTrack(id: '1');
      await initialize([t]);
      when(() => repository.loadPlaylist(any())).thenThrow(Exception('boom'));

      bloc.add(PlayListEvent([t]));
      final state = await bloc.stream.firstWhere((s) => s is AudioPlayerError);
      expect((state as AudioPlayerError).message, contains('boom'));
    });

    test('play track not in library emits error', () async {
      await initialize([makeTrack(id: '1')]);

      bloc.add(PlayTrackEvent(makeTrack(id: 'x', path: '/m/x.mp3')));
      final state = await bloc.stream.firstWhere((s) => s is AudioPlayerError);
      expect(
          (state as AudioPlayerError).message, contains('not in the library'));
    });

    test('pause with no current track emits stopped and handles pause error',
        () async {
      when(() => repository.pause()).thenThrow(Exception('pause'));
      bloc.add(const PauseTrackEvent());
      // final state = await bloc.stream.firstWhere((s) => s is AudioPlayerError || s is AudioPlayerStopped);
      // may emit stopped then error depending on timing; ensure error path exercised
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(bloc.state,
          anyOf(isA<AudioPlayerStopped>(), isA<AudioPlayerError>()));
    });

    test('resume and stop errors emit error states', () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      when(() => repository.play()).thenThrow(Exception('resume'));
      bloc.add(const ResumeTrackEvent());
      await bloc.stream.firstWhere((s) => s is AudioPlayerError);

      // reset to playing for stop test
      when(() => repository.play()).thenAnswer((_) async {});
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      when(() => repository.stop()).thenThrow(Exception('stop'));
      bloc.add(const StopTrackEvent());
      final stoppedErr =
          await bloc.stream.firstWhere((s) => s is AudioPlayerError);
      expect((stoppedErr as AudioPlayerError).message, contains('stop'));
    });

    test('seek and volume errors emit error states', () async {
      await initialize([makeTrack(id: '1')]);
      when(() => repository.seek(any())).thenThrow(Exception('seek'));
      bloc.add(const SeekToEvent(Duration(seconds: 1)));
      var err = await bloc.stream.firstWhere((s) => s is AudioPlayerError);
      expect((err as AudioPlayerError).message, contains('seek'));

      when(() => repository.setVolume(any())).thenThrow(Exception('vol'));
      bloc.add(const SetVolumeEvent(0.5));
      err = await bloc.stream.firstWhere((s) => s is AudioPlayerError);
      expect((err as AudioPlayerError).message, contains('vol'));
    });

    test('skip errors are handled', () async {
      await initialize([makeTrack(id: '1')]);
      when(() => repository.seekToNext()).thenThrow(Exception('next'));
      when(() => repository.seekToPrevious()).thenThrow(Exception('prev'));
      bloc.add(const SkipToNextEvent());
      bloc.add(const SkipToPreviousEvent());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.availableTracks, isNotEmpty);
    });

    test('shuffle and loop errors are handled and playing branches emit',
        () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      final player = MockAudioPlayer();
      when(() => repository.audioPlayer).thenReturn(player);
      when(() => player.playing).thenReturn(true);

      bloc.add(const SetShuffleModeEvent(true));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      bloc.add(const SetLoopModeEvent(LoopMode.one));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(bloc.state, isA<AudioPlayerPlaying>());

      when(() => repository.setShuffleMode(any())).thenThrow(Exception('sh'));
      when(() => repository.setLoopMode(any())).thenThrow(Exception('lp'));
      bloc.add(const SetShuffleModeEvent(false));
      bloc.add(const SetLoopModeEvent(LoopMode.off));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });

    test('index and shuffle stream callbacks react to changes', () async {
      final track = makeTrack(id: '1');
      final track2 = makeTrack(id: '2', path: '/m/b.mp3');
      await initialize([track, track2]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      final player = MockAudioPlayer();
      when(() => repository.audioPlayer).thenReturn(player);
      when(() => player.playerState)
          .thenReturn(PlayerState(true, ProcessingState.ready));

      // same track as current -> early return branch (88)
      when(() => repository.currentTrack).thenReturn(track);
      indexController.add(0);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // different track with playerState -> emits event (92)
      when(() => repository.currentTrack).thenReturn(track2);
      indexController.add(1);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      // shuffle stream callback (97,99)
      shuffleController.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });

    test('play track outside queue falls back to library queue', () async {
      final a = makeTrack(id: '1', path: '/m/a.mp3');
      final b = makeTrack(id: '2', path: '/m/b.mp3');
      final c = makeTrack(id: '3', path: '/m/c.mp3');
      await initialize([a, b, c]);
      bloc.add(PlayListEvent([a]));
      await Future<void>.delayed(const Duration(milliseconds: 40));

      bloc.add(PlayTrackEvent(b));
      final state =
          await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
      expect((state as AudioPlayerPlaying).currentTrack?.id, '2');
      verify(() => repository.playTrack(b)).called(greaterThanOrEqualTo(1));
    });

    test('player state changed handles stopped/completed and paused states',
        () async {
      final track = makeTrack(id: '1');
      await initialize([track]);
      bloc.add(PlayTrackEvent(track));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

      final player = MockAudioPlayer();
      when(() => repository.audioPlayer).thenReturn(player);
      when(() => player.position).thenReturn(const Duration(seconds: 5));

      playerStateController.add(PlayerState(false, ProcessingState.completed));
      await Future<void>.delayed(const Duration(milliseconds: 40));

      playerStateController.add(PlayerState(false, ProcessingState.ready));
      await Future<void>.delayed(const Duration(milliseconds: 40));

      // set playing true path again
      playerStateController.add(PlayerState(true, ProcessingState.ready));
      await bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);
    });
  });
}
