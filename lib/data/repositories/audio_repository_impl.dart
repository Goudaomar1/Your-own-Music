import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

import '../../domain/entities/audio_library_access.dart';
import '../../domain/entities/track.dart';
import '../../domain/repositories/audio_repository.dart';
import '../../services/audio_player_service.dart';
import '../datasources/local_audio_datasource.dart';

// AudioRepository implementation
class AudioRepositoryImpl implements AudioRepository {
  final AudioPlayerService audioPlayerService;
  final LocalAudioDataSource localDataSource;

  AudioRepositoryImpl({
    required this.audioPlayerService,
    required this.localDataSource,
  });

  @override
  Future<void> play() => audioPlayerService.play();

  @override
  Future<void> pause() => audioPlayerService.pause();

  @override
  Future<void> stop() => audioPlayerService.stop();

  @override
  Future<void> seek(Duration position) => audioPlayerService.seek(position);

  @override
  Future<void> setVolume(double volume) => audioPlayerService.setVolume(volume);

  @override
  Future<void> playTrack(Track track) => audioPlayerService.playTrack(track);

  @override
  Future<void> prepareTrack(Track track, Duration position) =>
      audioPlayerService.prepareTrack(track, position);

  @override
  Future<void> loadPlaylist(List<Track> tracks) =>
      audioPlayerService.loadPlaylist(tracks);

  @override
  Future<void> setShuffleMode(bool enabled) =>
      audioPlayerService.setShuffleMode(enabled);

  @override
  Future<void> setLoopMode(LoopMode mode) =>
      audioPlayerService.setLoopMode(mode);

  @override
  Future<void> seekToNext() => audioPlayerService.seekToNext();

  @override
  Future<void> seekToPrevious() => audioPlayerService.seekToPrevious();

  @override
  Future<AudioLibraryAccess> getLibraryAccess() =>
      localDataSource.getLibraryAccess();

  @override
  Future<AudioLibraryAccess> requestLibraryAccess() =>
      localDataSource.requestLibraryAccess();

  @override
  Future<bool> openLibrarySettings() => localDataSource.openLibrarySettings();

  @override
  Future<List<Track>> scanLocalMusic() async {
    return await localDataSource.getAllTracks();
  }

  @override
  Future<List<AlbumInfo>> scanAlbums() async {
    return await localDataSource.getAllAlbums();
  }

  @override
  Future<List<ArtistInfo>> scanArtists() async {
    return await localDataSource.getAllArtists();
  }

  @override
  Future<Uint8List?> getArtwork(int id) async {
    return await localDataSource.getArtwork(id);
  }

  @override
  Future<void> cacheArtwork(List<Track> tracks) async {
    return await localDataSource.cacheArtwork(tracks);
  }

  @override
  Future<void> dispose() => audioPlayerService.dispose();

  @override
  Stream<Duration> get positionStream => audioPlayerService.positionStream;

  @override
  Stream<Duration?> get durationStream => audioPlayerService.durationStream;

  @override
  Stream<PlayerState> get playerStateStream =>
      audioPlayerService.playerStateStream;

  @override
  Stream<int?> get currentIndexStream => audioPlayerService.currentIndexStream;

  @override
  Stream<bool> get shuffleModeEnabledStream =>
      audioPlayerService.shuffleModeEnabledStream;

  @override
  Stream<LoopMode> get loopModeStream => audioPlayerService.loopModeStream;

  @override
  bool get isShuffleEnabled => audioPlayerService.shuffleModeEnabled;

  @override
  LoopMode get loopMode => audioPlayerService.loopMode;

  @override
  Track? get currentTrack => audioPlayerService.currentTrack;

  @override
  AudioPlayer? get audioPlayer => audioPlayerService.player;
}
