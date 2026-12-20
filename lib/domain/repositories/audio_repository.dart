import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

import '../entities/audio_library_access.dart';
import '../entities/track.dart';

abstract class AudioRepository {
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);

  Future<void> playTrack(Track track);

  /// Loads [track] at [position] without starting playback.
  Future<void> prepareTrack(Track track, Duration position);

  Future<void> loadPlaylist(List<Track> tracks);

  Future<void> setShuffleMode(bool enabled);
  Future<void> setLoopMode(LoopMode mode);

  Future<void> seekToNext();
  Future<void> seekToPrevious();

  Future<AudioLibraryAccess> getLibraryAccess();
  Future<AudioLibraryAccess> requestLibraryAccess();
  Future<bool> openLibrarySettings();
  Future<List<Track>> scanLocalMusic();
  Future<List<AlbumInfo>> scanAlbums();
  Future<List<ArtistInfo>> scanArtists();
  Future<Uint8List?> getArtwork(int id);
  Future<void> cacheArtwork(List<Track> tracks);

  Future<void> dispose();

  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  Stream<PlayerState> get playerStateStream;
  Stream<int?> get currentIndexStream;
  Stream<bool> get shuffleModeEnabledStream;
  Stream<LoopMode> get loopModeStream;

  bool get isShuffleEnabled;
  LoopMode get loopMode;

  /// The track that is playing right now, resolved by its media id.
  Track? get currentTrack;

  AudioPlayer? get audioPlayer;
}
