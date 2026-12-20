import 'dart:async';

import 'package:audio_player_simple/services/audio_player_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/test_helpers.dart';

void main() {
  late MockAudioPlayer player;
  late AudioPlayerService service;

  setUpAll(registerFallbacks);

  setUp(() {
    player = MockAudioPlayer();
    service = AudioPlayerService(player: player);

    when(() => player.setAudioSource(any<AudioSource>()))
        .thenAnswer((_) async => null);
    when(() => player.seek(any(), index: any(named: 'index')))
        .thenAnswer((_) async {});
    when(() => player.play()).thenAnswer((_) async {});
    when(() => player.pause()).thenAnswer((_) async {});
    when(() => player.stop()).thenAnswer((_) async {});
    when(() => player.shuffle()).thenAnswer((_) async {});
    when(() => player.seekToNext()).thenAnswer((_) async {});
    when(() => player.seekToPrevious()).thenAnswer((_) async {});
    when(() => player.setShuffleModeEnabled(any())).thenAnswer((_) async {});
    when(() => player.setLoopMode(any())).thenAnswer((_) async {});
    when(() => player.setVolume(any())).thenAnswer((_) async {});
    when(() => player.dispose()).thenAnswer((_) async {});
    when(() => player.audioSource).thenReturn(null);
    when(() => player.currentIndex).thenReturn(null);
    when(() => player.shuffleModeEnabled).thenReturn(false);
    when(() => player.loopMode).thenReturn(LoopMode.off);
    when(() => player.hasNext).thenReturn(false);
    when(() => player.hasPrevious).thenReturn(false);
  });

  AudioSource sourceFor(String id, String path) {
    return AudioSource.uri(
      Uri.file(path),
      tag: MediaItem(id: id, title: 'Song $id'),
    );
  }

  group('loadPlaylist', () {
    test('drops tracks without a path', () async {
      await service.loadPlaylist([
        makeTrack(id: '1', path: null),
        makeTrack(id: '2', path: '/music/a.mp3'),
      ]);

      verify(() => player.setAudioSource(any())).called(1);
    });

    test('drops duplicate paths', () async {
      await service.loadPlaylist([
        makeTrack(id: '1', path: '/music/a.mp3'),
        makeTrack(id: '2', path: '/music/A.MP3'),
      ]);

      verify(() => player.setAudioSource(any())).called(1);
    });

    test('loads the queue into the player', () async {
      await service.loadPlaylist([makeTrack(id: '1')]);

      verify(() => player.setAudioSource(any())).called(1);
    });
  });

  group('playTrack', () {
    test('throws when the path is empty', () async {
      expect(
        () => service.playTrack(makeTrack(path: '')),
        throwsA(isA<Exception>()),
      );
    });

    test('seeks to the position of the track and plays it', () async {
      final track = makeTrack(id: '1', path: '/music/a.mp3');
      await service.loadPlaylist([track]);
      when(() => player.audioSource)
          .thenReturn(ConcatenatingAudioSource(children: [
        sourceFor('1', '/music/a.mp3'),
      ]));

      await service.playTrack(track);

      verify(() => player.seek(Duration.zero, index: 0)).called(1);
      verify(() => player.play()).called(1);
    });

    test('falls back to a single source when the track is not queued',
        () async {
      final track = makeTrack(id: '9', path: '/music/other.mp3');
      when(() => player.audioSource)
          .thenReturn(ConcatenatingAudioSource(children: [
        sourceFor('1', '/music/a.mp3'),
      ]));

      await service.playTrack(track);

      verify(() => player.setAudioSource(any())).called(1);
      verify(() => player.play()).called(1);
    });
  });

  group('currentTrack', () {
    test('is null when nothing is loaded', () {
      expect(service.currentTrack, isNull);
    });

    test('resolves the track by its media id', () async {
      final track = makeTrack(id: '1', path: '/music/a.mp3');
      await service.loadPlaylist([track]);
      when(() => player.audioSource)
          .thenReturn(ConcatenatingAudioSource(children: [
        sourceFor('1', '/music/a.mp3'),
      ]));
      when(() => player.currentIndex).thenReturn(0);

      expect(service.currentTrack?.id, '1');
    });

    test('still resolves correctly with shuffle on', () async {
      final first = makeTrack(id: '1', path: '/music/a.mp3');
      final second = makeTrack(id: '2', path: '/music/b.mp3');
      await service.loadPlaylist([first, second]);
      when(() => player.audioSource)
          .thenReturn(ConcatenatingAudioSource(children: [
        sourceFor('1', '/music/a.mp3'),
        sourceFor('2', '/music/b.mp3'),
      ]));
      when(() => player.currentIndex).thenReturn(0);
      // The shuffled order would put the second track first. The player index
      // is still in the original order, so the first track must be returned.
      when(() => player.shuffleModeEnabled).thenReturn(true);
      when(() => player.shuffleIndices).thenReturn([1, 0]);

      expect(service.currentTrack?.id, '1');
    });

    test('resolves by path when id is missing', () async {
      final track = makeTrack(id: '', path: '/music/a.mp3');
      await service.loadPlaylist([track]);
      when(() => player.audioSource)
          .thenReturn(ConcatenatingAudioSource(children: [
        sourceFor('/music/a.mp3', '/music/a.mp3'),
      ]));
      when(() => player.currentIndex).thenReturn(0);

      expect(service.currentTrack?.path, '/music/a.mp3');
    });
  });

  group('prepareTrack', () {
    test('seeks to the track and position without playing', () async {
      final track = makeTrack(id: '1', path: '/music/a.mp3');
      await service.loadPlaylist([track]);

      await service.prepareTrack(track, const Duration(seconds: 5));

      verify(() => player.seek(const Duration(seconds: 5), index: 0)).called(1);
      verifyNever(() => player.play());
    });

    test('does nothing when the track is not in the queue', () async {
      final queued = makeTrack(id: '1', path: '/music/a.mp3');
      final other = makeTrack(id: '2', path: '/music/b.mp3');
      await service.loadPlaylist([queued]);

      await service.prepareTrack(other, Duration.zero);

      verifyNever(() => player.seek(any(), index: any(named: 'index')));
    });
  });

  group('interruptions', () {
    late MockAudioSession session;
    late StreamController<AudioInterruptionEvent> controller;
    late AudioPlayerService interruptionService;

    setUp(() {
      session = MockAudioSession();
      controller = StreamController<AudioInterruptionEvent>.broadcast();
      when(() => session.interruptionEventStream)
          .thenAnswer((_) => controller.stream);
      interruptionService =
          AudioPlayerService(player: player, session: session);
    });

    tearDown(() async {
      await controller.close();
      await interruptionService.dispose();
    });

    Future<void> flush() => Future<void>.delayed(Duration.zero);

    test('pauses a playing player when a pause-type interruption begins',
        () async {
      when(() => player.playing).thenReturn(true);
      controller.add(
          AudioInterruptionEvent(true, AudioInterruptionType.pause));
      await flush();

      verify(() => player.pause()).called(1);
    });

    test('resumes when a pause-type interruption ends', () async {
      when(() => player.playing).thenReturn(true);
      controller.add(
          AudioInterruptionEvent(true, AudioInterruptionType.pause));
      await flush();
      verify(() => player.pause()).called(1);

      controller.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause));
      await flush();

      verify(() => player.play()).called(1);
    });

    test('resumes when an unknown-type interruption ends as a pause',
        () async {
      when(() => player.playing).thenReturn(true);
      controller.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown));
      await flush();
      verify(() => player.pause()).called(1);

      controller.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause));
      await flush();

      verify(() => player.play()).called(1);
    });

    test('does not pause or resume when the interruption began while '
        'paused', () async {
      when(() => player.playing).thenReturn(false);
      controller.add(
          AudioInterruptionEvent(true, AudioInterruptionType.pause));
      await flush();

      verifyNever(() => player.pause());

      controller.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause));
      await flush();

      verifyNever(() => player.play());
    });

    test('does not resume when the interruption end is unknown', () async {
      when(() => player.playing).thenReturn(true);
      controller.add(
          AudioInterruptionEvent(true, AudioInterruptionType.unknown));
      await flush();
      verify(() => player.pause()).called(1);

      controller.add(
          AudioInterruptionEvent(false, AudioInterruptionType.unknown));
      await flush();

      verifyNever(() => player.play());
    });

    test('does not pause for a duck', () async {
      controller.add(
          AudioInterruptionEvent(true, AudioInterruptionType.duck));
      await flush();

      verifyNever(() => player.pause());

      controller.add(
          AudioInterruptionEvent(false, AudioInterruptionType.duck));
      await flush();

      verifyNever(() => player.play());
    });
  });

  group('navigation', () {
    test('seekToNext moves to the next track when there is one', () async {
      when(() => player.hasNext).thenReturn(true);

      await service.seekToNext();

      verify(() => player.seekToNext()).called(1);
    });

    test('seekToNext wraps to the first track when there is no next',
        () async {
      await service.loadPlaylist([makeTrack(id: '1')]);

      await service.seekToNext();

      verify(() => player.seek(Duration.zero, index: 0)).called(1);
    });

    test('seekToPrevious moves to previous track when there is one', () async {
      when(() => player.hasPrevious).thenReturn(true);

      await service.seekToPrevious();

      verify(() => player.seekToPrevious()).called(1);
    });

    test('seekToPrevious restarts the first track when there is no previous',
        () async {
      await service.loadPlaylist([makeTrack(id: '1')]);

      await service.seekToPrevious();

      verify(() => player.seek(Duration.zero, index: 0)).called(1);
    });
  });

  group('player settings', () {
    test('setShuffleMode enables shuffle and shuffles the queue', () async {
      await service.setShuffleMode(true);

      verify(() => player.setShuffleModeEnabled(true)).called(1);
      verify(() => player.shuffle()).called(1);
    });

    test('setShuffleMode off does not shuffle', () async {
      await service.setShuffleMode(false);

      verify(() => player.setShuffleModeEnabled(false)).called(1);
      verifyNever(() => player.shuffle());
    });

    test('setLoopMode and setVolume reach the player', () async {
      await service.setLoopMode(LoopMode.all);
      await service.setVolume(0.5);

      verify(() => player.setLoopMode(LoopMode.all)).called(1);
      verify(() => player.setVolume(0.5)).called(1);
    });

    test('play pause stop seek reach the player', () async {
      await service.play();
      await service.pause();
      await service.stop();
      await service.seek(const Duration(seconds: 3));

      verify(() => player.play()).called(1);
      verify(() => player.pause()).called(1);
      verify(() => player.stop()).called(1);
      verify(() => player.seek(const Duration(seconds: 3))).called(1);
    });

    test('exposes player, streams and state getters', () {
      when(() => player.positionStream)
          .thenAnswer((_) => const Stream<Duration>.empty());
      when(() => player.durationStream)
          .thenAnswer((_) => const Stream<Duration?>.empty());
      when(() => player.playerStateStream)
          .thenAnswer((_) => const Stream<PlayerState>.empty());
      when(() => player.currentIndexStream)
          .thenAnswer((_) => const Stream<int?>.empty());
      when(() => player.shuffleModeEnabledStream)
          .thenAnswer((_) => const Stream<bool>.empty());
      when(() => player.loopModeStream)
          .thenAnswer((_) => const Stream<LoopMode>.empty());
      when(() => player.currentIndex).thenReturn(2);
      when(() => player.playerState)
          .thenReturn(PlayerState(false, ProcessingState.ready));
      when(() => player.duration).thenReturn(const Duration(seconds: 10));
      when(() => player.position).thenReturn(const Duration(seconds: 4));
      when(() => player.playing).thenReturn(true);
      when(() => player.volume).thenReturn(0.7);
      when(() => player.shuffleModeEnabled).thenReturn(true);
      when(() => player.loopMode).thenReturn(LoopMode.one);

      expect(service.player, same(player));
      expect(service.positionStream, isA<Stream<Duration>>());
      expect(service.durationStream, isA<Stream<Duration?>>());
      expect(service.playerStateStream, isA<Stream<PlayerState>>());
      expect(service.currentIndexStream, isA<Stream<int?>>());
      expect(service.shuffleModeEnabledStream, isA<Stream<bool>>());
      expect(service.loopModeStream, isA<Stream<LoopMode>>());
      expect(service.currentIndex, 2);
      expect(service.playerState?.processingState, ProcessingState.ready);
      expect(service.duration, const Duration(seconds: 10));
      expect(service.position, const Duration(seconds: 4));
      expect(service.isPlaying, isTrue);
      expect(service.volume, 0.7);
      expect(service.shuffleModeEnabled, isTrue);
      expect(service.loopMode, LoopMode.one);
    });

    test('dispose disposes the player', () async {
      await service.dispose();
      verify(() => player.dispose()).called(1);
    });
  });
}
