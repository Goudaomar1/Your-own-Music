import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../core/errors/audio_exceptions.dart';
import '../core/utils/artwork_cache.dart';
import '../domain/entities/track.dart';

class AudioPlayerService {
  final AudioPlayer _player;
  final AudioSession? _session;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  bool _playInterrupted = false;
  List<Track> _currentQueue = [];

  AudioPlayerService({AudioPlayer? player, AudioSession? session})
      : _player = player ?? AudioPlayer(),
        _session = session {
    _watchInterruptions();
  }

  /// Pauses playback when a phone call or another app takes audio focus.
  ///
  /// just_audio handles interruptions too, but it may duck (lower the volume)
  /// instead of pausing depending on the device. Pausing explicitly matches
  /// what users expect from a music player.
  ///
  /// A pause-type interruption (a call, or another app taking audio focus,
  /// e.g. a notification sound) pauses a playing player, and playback is
  /// resumed automatically when the interruption ends. Duck interruptions
  /// (e.g. navigation prompts) are left to the platform: they neither pause
  /// nor resume.
  void _watchInterruptions() {
    final session = _session;
    if (session == null) return;
    _interruptionSub = session.interruptionEventStream.listen((event) {
      if (event.begin) {
        if (event.type == AudioInterruptionType.duck) return;
        // Only pause when something is actually playing; a player that is
        // already paused stays paused and is not resumed when the
        // interruption ends.
        if (!_player.playing) return;
        unawaited(_player.pause());
        _playInterrupted = true;
      } else {
        if (event.type == AudioInterruptionType.duck) return;
        // An unknown end means the platform will not resume, so the flag
        // is dropped without playing.
        if (event.type != AudioInterruptionType.pause) {
          _playInterrupted = false;
          return;
        }
        if (_playInterrupted) {
          _playInterrupted = false;
          unawaited(_player.play());
        }
      }
    });
  }

  AudioPlayer get player => _player;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<int?> get currentIndexStream => _player.currentIndexStream;
  Stream<bool> get shuffleModeEnabledStream => _player.shuffleModeEnabledStream;
  Stream<LoopMode> get loopModeStream => _player.loopModeStream;

  Uri? _artUriFor(Track track) => ArtworkCache.fileFor(track.artworkId)?.uri;

  AudioSource _sourceFor(Track track) {
    final path = track.path ?? '';
    return AudioSource.uri(
      Uri.file(path),
      tag: MediaItem(
        id: track.id ?? path,
        title: track.title ?? 'Unknown Title',
        artist: track.artist ?? 'Unknown Artist',
        album: track.album,
        duration: track.duration,
        artUri: _artUriFor(track),
      ),
    );
  }

  /// The track that is playing right now, resolved by its media id.
  ///
  /// The player index is always a position in the original sequence, even
  /// when shuffle is on, so it maps straight onto [sequence].
  Track? get currentTrack {
    final source = _player.audioSource;
    final index = _player.currentIndex;
    if (source is! ConcatenatingAudioSource || index == null) return null;

    final sequence = source.sequence;
    if (index < 0 || index >= sequence.length) return null;

    final tag = sequence[index].tag;
    final id = tag is MediaItem ? tag.id : null;
    if (id == null) return null;
    for (final track in _currentQueue) {
      if (_keyOf(track) == id) return track;
    }
    return null;
  }

  /// The identity of a track: its media store id, or its path when it has none.
  static String? _keyOf(Track track) {
    final id = track.id;
    if (id != null && id.isNotEmpty) return id;
    final path = track.path;
    if (path == null || path.isEmpty) return null;
    return path;
  }

  /// Where [track] sits in the player's current playback order.
  ///
  /// The queue and the audio source share one order, and the player indexes
  /// that order directly, so the queue position is the index to seek to.
  int? _playbackPositionOf(Track track) {
    final key = _keyOf(track);
    if (key == null) return null;

    for (var i = 0; i < _currentQueue.length; i++) {
      if (_keyOf(_currentQueue[i]) == key) return i;
    }
    return null;
  }

  Future<void> playTrack(Track track) async {
    try {
      final path = track.path;
      if (path == null || path.isEmpty) {
        throw AudioPlaybackException('Track path is empty');
      }

      if (_player.audioSource is ConcatenatingAudioSource) {
        final position = _playbackPositionOf(track);
        if (position != null) {
          await _player.seek(Duration.zero, index: position);
          await _player.play();
          return;
        }
      }

      await _player.setAudioSource(_sourceFor(track));
      await _player.play();
    } catch (e) {
      throw AudioPlaybackException('Failed to play track: ${e.toString()}');
    }
  }

  /// Loads [track] at [position] without starting playback.
  ///
  /// Used to restore the last track on launch: the queue is already loaded,
  /// so we only need to move the player to the right item and position.
  Future<void> prepareTrack(Track track, Duration position) async {
    final index = _playbackPositionOf(track);
    if (index == null) return;
    await _player.seek(position, index: index);
  }

  Future<void> loadPlaylist(List<Track> tracks) async {
    final seen = <String>{};
    final deduped = <Track>[];
    final audioSources = <AudioSource>[];
    for (final track in tracks) {
      final path = track.path;
      if (path == null || path.isEmpty) continue;
      final key = path.toLowerCase();
      if (seen.contains(key)) continue;
      seen.add(key);
      deduped.add(track);
      audioSources.add(_sourceFor(track));
    }
    _currentQueue = deduped;

    if (audioSources.isNotEmpty) {
      await _player
          .setAudioSource(ConcatenatingAudioSource(children: audioSources));
    }
  }

  Future<void> setShuffleMode(bool enabled) async {
    await _player.setShuffleModeEnabled(enabled);
    if (enabled) {
      await _player.shuffle();
    }
  }

  Future<void> seekToNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
    } else if (_currentQueue.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
    }
  }

  Future<void> seekToPrevious() async {
    if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else if (_currentQueue.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
    }
  }

  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);

  Future<void> play() => _player.play();
  Future<void> pause() => _player.pause();
  Future<void> stop() => _player.stop();
  Future<void> seek(Duration position) => _player.seek(position);
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  Future<void> dispose() async {
    await _interruptionSub?.cancel();
    await _player.dispose();
  }

  int? get currentIndex => _player.currentIndex;
  PlayerState? get playerState => _player.playerState;
  Duration? get duration => _player.duration;
  Duration get position => _player.position;
  bool get isPlaying => _player.playing;
  double get volume => _player.volume;
  bool get shuffleModeEnabled => _player.shuffleModeEnabled;
  LoopMode get loopMode => _player.loopMode;
}
