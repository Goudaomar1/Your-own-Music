import 'package:equatable/equatable.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;

import '../../domain/entities/audio_library_access.dart';
import '../../domain/entities/track.dart';

abstract class AudioPlayerState {
  const AudioPlayerState();
}

class AudioPlayerInitial extends AudioPlayerState {
  const AudioPlayerInitial();
}

class AudioPlayerLoading extends AudioPlayerState {
  const AudioPlayerLoading();
}

class AudioPlayerReady extends AudioPlayerState with EquatableMixin {
  final List<Track> availableTracks;
  final List<AlbumInfo> albums;
  final List<ArtistInfo> artists;

  const AudioPlayerReady(
    this.availableTracks, {
    this.albums = const [],
    this.artists = const [],
  });

  @override
  List<Object?> get props => [availableTracks, albums, artists];
}

class AudioPlayerPlaying extends AudioPlayerState with EquatableMixin {
  final Track? currentTrack;
  final bool isShuffleEnabled;
  final LoopMode loopMode;

  const AudioPlayerPlaying({
    this.currentTrack,
    this.isShuffleEnabled = false,
    this.loopMode = LoopMode.off,
  });

  @override
  List<Object?> get props => [currentTrack, isShuffleEnabled, loopMode];
}

class AudioPlayerPaused extends AudioPlayerState with EquatableMixin {
  final Track? currentTrack;
  final bool isShuffleEnabled;
  final LoopMode loopMode;

  const AudioPlayerPaused({
    this.currentTrack,
    this.isShuffleEnabled = false,
    this.loopMode = LoopMode.off,
  });

  @override
  List<Object?> get props => [currentTrack, isShuffleEnabled, loopMode];
}

class AudioPlayerStopped extends AudioPlayerState {
  const AudioPlayerStopped();
}

class AudioPlayerError extends AudioPlayerState {
  final String message;
  const AudioPlayerError(this.message);
}

class AudioLibraryAccessRequired extends AudioPlayerState {
  final AudioLibraryAccess access;

  const AudioLibraryAccessRequired(this.access);
}
