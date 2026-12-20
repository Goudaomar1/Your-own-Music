import 'package:just_audio/just_audio.dart';

import '../../domain/entities/track.dart';

abstract class AudioPlayerEvent {
  const AudioPlayerEvent();
}

class InitializeAppEvent extends AudioPlayerEvent {
  final bool requestAccess;
  final bool checkAccessOnly;

  const InitializeAppEvent()
      : requestAccess = false,
        checkAccessOnly = false;

  const InitializeAppEvent.requestAccess()
      : requestAccess = true,
        checkAccessOnly = false;

  const InitializeAppEvent.checkAccess()
      : requestAccess = false,
        checkAccessOnly = true;
}

class OpenAudioLibrarySettingsEvent extends AudioPlayerEvent {
  const OpenAudioLibrarySettingsEvent();
}

class PlayTrackEvent extends AudioPlayerEvent {
  final Track track;
  const PlayTrackEvent(this.track);
}

/// Replaces the playback queue and starts playing it.
///
/// One event, so the queue is always set before the track is played. Sending
/// a queue event and a play event separately lets them interleave.
class PlayListEvent extends AudioPlayerEvent {
  final List<Track> tracks;

  /// The track to start with. When null, the first slot of the queue plays.
  final Track? startWith;

  /// Whether the queue is shuffled before it plays.
  final bool shuffle;

  const PlayListEvent(
    this.tracks, {
    this.startWith,
    this.shuffle = false,
  });
}

class PauseTrackEvent extends AudioPlayerEvent {
  const PauseTrackEvent();
}

class ResumeTrackEvent extends AudioPlayerEvent {
  const ResumeTrackEvent();
}

class SkipToNextEvent extends AudioPlayerEvent {
  const SkipToNextEvent();
}

class SkipToPreviousEvent extends AudioPlayerEvent {
  const SkipToPreviousEvent();
}

class SeekToEvent extends AudioPlayerEvent {
  final Duration position;
  const SeekToEvent(this.position);
}

class PlayerStateChangedEvent extends AudioPlayerEvent {
  final PlayerState state;
  const PlayerStateChangedEvent(this.state);
}

class SetVolumeEvent extends AudioPlayerEvent {
  final double volume;
  const SetVolumeEvent(this.volume);
}

class StopTrackEvent extends AudioPlayerEvent {
  const StopTrackEvent();
}

class SetShuffleModeEvent extends AudioPlayerEvent {
  final bool enabled;
  const SetShuffleModeEvent(this.enabled);
}

class SetLoopModeEvent extends AudioPlayerEvent {
  final LoopMode mode;
  const SetLoopModeEvent(this.mode);
}

class UpdateShortTracksFilterEvent extends AudioPlayerEvent {
  final bool showShortTracks;
  const UpdateShortTracksFilterEvent(this.showShortTracks);
}
