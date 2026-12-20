import 'dart:typed_data';

import 'package:audio_player_simple/data/repositories/audio_repository_impl.dart';
import 'package:audio_player_simple/domain/entities/audio_library_access.dart';
import 'package:audio_player_simple/domain/entities/track.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/test_helpers.dart';

void main() {
  late MockAudioPlayerService service;
  late MockLocalAudioDataSource dataSource;
  late AudioRepositoryImpl repository;

  setUpAll(registerFallbacks);

  setUp(() {
    service = MockAudioPlayerService();
    dataSource = MockLocalAudioDataSource();
    repository = AudioRepositoryImpl(
      audioPlayerService: service,
      localDataSource: dataSource,
    );

    when(() => service.play()).thenAnswer((_) async {});
    when(() => service.pause()).thenAnswer((_) async {});
    when(() => service.stop()).thenAnswer((_) async {});
    when(() => service.seek(any())).thenAnswer((_) async {});
    when(() => service.setVolume(any())).thenAnswer((_) async {});
    when(() => service.playTrack(any())).thenAnswer((_) async {});
    when(() => service.loadPlaylist(any())).thenAnswer((_) async {});
    when(() => service.setShuffleMode(any())).thenAnswer((_) async {});
    when(() => service.setLoopMode(any())).thenAnswer((_) async {});
    when(() => service.seekToNext()).thenAnswer((_) async {});
    when(() => service.seekToPrevious()).thenAnswer((_) async {});
    when(() => service.dispose()).thenAnswer((_) async {});
  });

  test('play delegates to the service', () async {
    await repository.play();
    verify(() => service.play()).called(1);
  });

  test('pause and stop delegate to the service', () async {
    await repository.pause();
    await repository.stop();
    verify(() => service.pause()).called(1);
    verify(() => service.stop()).called(1);
  });

  test('seek delegates to the service', () async {
    await repository.seek(const Duration(seconds: 5));
    verify(() => service.seek(const Duration(seconds: 5))).called(1);
  });

  test('setVolume delegates to the service', () async {
    await repository.setVolume(0.4);
    verify(() => service.setVolume(0.4)).called(1);
  });

  test('playTrack delegates to the service', () async {
    final track = makeTrack();
    await repository.playTrack(track);
    verify(() => service.playTrack(track)).called(1);
  });

  test('loadPlaylist delegates to the service', () async {
    final tracks = [makeTrack()];
    await repository.loadPlaylist(tracks);
    verify(() => service.loadPlaylist(tracks)).called(1);
  });

  test('setShuffleMode and setLoopMode delegate to the service', () async {
    await repository.setShuffleMode(true);
    await repository.setLoopMode(LoopMode.all);
    verify(() => service.setShuffleMode(true)).called(1);
    verify(() => service.setLoopMode(LoopMode.all)).called(1);
  });

  test('seekToNext and seekToPrevious delegate to the service', () async {
    await repository.seekToNext();
    await repository.seekToPrevious();
    verify(() => service.seekToNext()).called(1);
    verify(() => service.seekToPrevious()).called(1);
  });

  test('delegates library access and settings to the data source', () async {
    when(() => dataSource.getLibraryAccess())
        .thenAnswer((_) async => AudioLibraryAccess.denied);
    when(() => dataSource.requestLibraryAccess())
        .thenAnswer((_) async => AudioLibraryAccess.granted);
    when(() => dataSource.openLibrarySettings()).thenAnswer((_) async => true);

    expect(await repository.getLibraryAccess(), AudioLibraryAccess.denied);
    expect(await repository.requestLibraryAccess(), AudioLibraryAccess.granted);
    expect(await repository.openLibrarySettings(), isTrue);
  });

  test('scanLocalMusic returns the tracks from the data source', () async {
    final tracks = [makeTrack()];
    when(() => dataSource.getAllTracks()).thenAnswer((_) async => tracks);

    expect(await repository.scanLocalMusic(), tracks);
  });

  test('scanAlbums and scanArtists return the lists from the data source',
      () async {
    const albums = [AlbumInfo(id: 1, name: 'A', artist: 'B', numOfSongs: 2)];
    const artists = [ArtistInfo(id: 1, name: 'A', numberOfTracks: 2)];
    when(() => dataSource.getAllAlbums()).thenAnswer((_) async => albums);
    when(() => dataSource.getAllArtists()).thenAnswer((_) async => artists);

    expect(await repository.scanAlbums(), albums);
    expect(await repository.scanArtists(), artists);
  });

  test('getArtwork and cacheArtwork delegate to the data source', () async {
    final bytes = Uint8List.fromList([1]);
    when(() => dataSource.getArtwork(1)).thenAnswer((_) async => bytes);
    when(() => dataSource.cacheArtwork(any())).thenAnswer((_) async {});

    expect(await repository.getArtwork(1), bytes);
    await repository.cacheArtwork([makeTrack()]);
    verify(() => dataSource.cacheArtwork(any())).called(1);
  });

  test('the playback flags and the current track come from the service', () {
    final track = makeTrack();
    final fakePlayer = MockAudioPlayer();
    when(() => service.shuffleModeEnabled).thenReturn(true);
    when(() => service.loopMode).thenReturn(LoopMode.one);
    when(() => service.currentTrack).thenReturn(track);
    when(() => service.player).thenReturn(fakePlayer);

    expect(repository.isShuffleEnabled, isTrue);
    expect(repository.loopMode, LoopMode.one);
    expect(repository.currentTrack, track);
    expect(repository.audioPlayer, same(fakePlayer));
  });

  test('streams delegate to the service', () {
    when(() => service.positionStream)
        .thenAnswer((_) => const Stream<Duration>.empty());
    when(() => service.durationStream)
        .thenAnswer((_) => const Stream<Duration?>.empty());
    when(() => service.playerStateStream)
        .thenAnswer((_) => const Stream<PlayerState>.empty());
    when(() => service.currentIndexStream)
        .thenAnswer((_) => const Stream<int?>.empty());
    when(() => service.shuffleModeEnabledStream)
        .thenAnswer((_) => const Stream<bool>.empty());
    when(() => service.loopModeStream)
        .thenAnswer((_) => const Stream<LoopMode>.empty());

    expect(repository.positionStream, isA<Stream<Duration>>());
    expect(repository.durationStream, isA<Stream<Duration?>>());
    expect(repository.playerStateStream, isA<Stream<PlayerState>>());
    expect(repository.currentIndexStream, isA<Stream<int?>>());
    expect(repository.shuffleModeEnabledStream, isA<Stream<bool>>());
    expect(repository.loopModeStream, isA<Stream<LoopMode>>());
  });

  test('dispose delegates to the service', () async {
    await repository.dispose();
    verify(() => service.dispose()).called(1);
  });
}
