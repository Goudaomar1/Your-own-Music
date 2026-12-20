import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';

import '../../domain/entities/audio_library_access.dart';
import '../../domain/entities/track.dart';
import '../../domain/repositories/audio_repository.dart';
import 'audio_player_event.dart';
import 'audio_player_state.dart';
import 'settings_cubit.dart';

class AudioPlayerBloc extends Bloc<AudioPlayerEvent, AudioPlayerState> {
  final AudioRepository repository;
  final SettingsCubit settings;

  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<int?>? _currentIndexSub;
  StreamSubscription<bool>? _shuffleModeSub;
  bool _playerStateSubActive = false;

  /// Everything the scanner found.
  List<Track> _allTracks = [];

  /// The library the user browses. Never changed by playback.
  List<Track> _library = [];

  /// The list that is playing right now.
  List<Track> _queue = [];
  List<AlbumInfo> _albums = [];
  List<ArtistInfo> _artists = [];
  Track? _currentTrack;
  bool _queueLoadedIntoService = false;
  AudioLibraryAccess? _libraryAccess;
  bool _refreshingLibrary = false;
  bool _openingLibrarySettings = false;

  AudioPlayerBloc({required this.repository, required this.settings})
      : super(const AudioPlayerInitial()) {
    on<InitializeAppEvent>(_onInitializeApp);
    on<OpenAudioLibrarySettingsEvent>(_onOpenLibrarySettings);
    on<PlayListEvent>(_onPlayList);
    on<PlayTrackEvent>(_onPlayTrack);
    on<PauseTrackEvent>(_onPauseTrack);
    on<ResumeTrackEvent>(_onResumeTrack);
    on<SkipToNextEvent>(_onSkipToNext);
    on<SkipToPreviousEvent>(_onSkipToPrevious);
    on<SeekToEvent>(_onSeekTo);
    on<SetVolumeEvent>(_onSetVolume);
    on<StopTrackEvent>(_onStopTrack);
    on<PlayerStateChangedEvent>(_onPlayerStateChanged);
    on<SetShuffleModeEvent>(_onSetShuffleMode);
    on<SetLoopModeEvent>(_onSetLoopMode);
    on<UpdateShortTracksFilterEvent>(_onUpdateShortTracksFilter);
  }

  /// State-independent access to the current library. Safe to read in any
  /// state (Loading/Playing/Paused/Ready) so views never "lose" their data
  /// just because playback started or a refresh is in flight.
  List<Track> get availableTracks => List.unmodifiable(_library);
  List<AlbumInfo> get albums => List.unmodifiable(_albums);
  List<ArtistInfo> get artists => List.unmodifiable(_artists);
  AudioLibraryAccess? get libraryAccess => _libraryAccess;

  /// The track playback is on right now, independent of the current state.
  ///
  /// `Loading` and `Ready` carry no track, but the player keeps its track
  /// during a rescan. Views read it from here so they do not blank out while
  /// a refresh is in flight.
  Track? get currentTrack => _currentTrack;

  /// The identity of a track: its media store id, or its path when it has none.
  static String? _keyOf(Track track) {
    final id = track.id;
    if (id != null && id.isNotEmpty) return id;
    final path = track.path;
    if (path == null || path.isEmpty) return null;
    return path;
  }

  static bool _sameTrack(Track a, Track b) {
    final key = _keyOf(a);
    return key != null && key == _keyOf(b);
  }

  void _ensurePlayerStateSubscription() {
    if (_playerStateSubActive) return;
    _playerStateSub?.cancel();
    _currentIndexSub?.cancel();
    _shuffleModeSub?.cancel();

    _playerStateSub = repository.playerStateStream.listen((playerState) {
      add(PlayerStateChangedEvent(playerState));
    });

    _currentIndexSub = repository.currentIndexStream.listen((index) {
      // The player reports a position, not an identity. The service resolves
      // the position back to the track it belongs to.
      final track = repository.currentTrack;
      if (track == null) return;
      final current = _currentTrack;
      if (current != null && _sameTrack(track, current)) return;
      _currentTrack = track;
      final ps = repository.audioPlayer?.playerState;
      if (ps != null) {
        add(PlayerStateChangedEvent(ps));
      }
    });

    _shuffleModeSub = repository.shuffleModeEnabledStream.listen((enabled) {
      final ps = repository.audioPlayer?.playerState;
      if (ps != null) {
        add(PlayerStateChangedEvent(ps));
      }
    });

    _playerStateSubActive = true;
  }

  List<Track> _dedupTracks(List<Track> input) {
    final seenIds = <String>{};
    final seenPaths = <String>{};
    final out = <Track>[];
    for (final t in input) {
      final id = t.id ?? '';
      final path = (t.path ?? '').trim().toLowerCase();
      if (id.isNotEmpty) {
        if (seenIds.contains(id)) continue;
        seenIds.add(id);
      }
      if (path.isNotEmpty) {
        if (seenPaths.contains(path)) continue;
        seenPaths.add(path);
      }
      out.add(t);
    }
    return out;
  }

  List<Track> _applyShortTrackFilter(List<Track> tracks) {
    final showShort = settings.state.showShortTracks;
    if (showShort) return tracks;
    return tracks
        .where((t) => t.duration == null || t.duration!.inMilliseconds >= 60000)
        .toList();
  }

  bool _queueContains(Track track) => _queue.any((t) => _sameTrack(t, track));

  Future<void> _onInitializeApp(
      InitializeAppEvent event, Emitter<AudioPlayerState> emit) async {
    if (_refreshingLibrary) return;
    _refreshingLibrary = true;

    try {
      final previousAccess = _libraryAccess;
      final access = _libraryAccess = event.requestAccess
          ? await repository.requestLibraryAccess()
          : await repository.getLibraryAccess();
      if (event.checkAccessOnly && access == previousAccess) return;
      if (access != AudioLibraryAccess.granted) {
        _allTracks = [];
        _library = [];
        _albums = [];
        _artists = [];
        emit(AudioLibraryAccessRequired(access));
        return;
      }
      await _scanLibrary(emit);
    } catch (e) {
      debugPrint('[AudioPlayerBloc] InitializeApp error: $e');
      emit(AudioPlayerError(e.toString()));
    } finally {
      _refreshingLibrary = false;
    }
  }

  Future<void> _onOpenLibrarySettings(OpenAudioLibrarySettingsEvent event,
      Emitter<AudioPlayerState> emit) async {
    if (_openingLibrarySettings) return;
    _openingLibrarySettings = true;
    try {
      if (!await repository.openLibrarySettings()) {
        emit(const AudioPlayerError('Could not open Android settings'));
      }
    } catch (e) {
      debugPrint('[AudioPlayerBloc] Open settings error: $e');
      emit(const AudioPlayerError('Could not open Android settings'));
    } finally {
      _openingLibrarySettings = false;
    }
  }

  Future<void> _scanLibrary(Emitter<AudioPlayerState> emit) async {
    // A rescan must not stop playback, forget the current track, or reset
    // shuffle/repeat. Capture what the player is doing before the loading
    // state replaces the current one.
    final wasPlaying = state is AudioPlayerPlaying ||
        (repository.audioPlayer?.playing ?? false);
    final previousTrack = _currentTrack ?? repository.currentTrack;
    final previousQueue = List<Track>.from(_queue);

    emit(const AudioPlayerLoading());
    final tracks = await repository.scanLocalMusic();
    final albumArtistResults = await Future.wait([
      repository.scanAlbums(),
      repository.scanArtists(),
    ]);
    _albums = albumArtistResults[0] as List<AlbumInfo>;
    _artists = albumArtistResults[1] as List<ArtistInfo>;

    _allTracks = _dedupTracks(tracks);
    _library = _applyShortTrackFilter(_allTracks);

    if (previousTrack != null) {
      // Playback owns its queue. Keep the one already loaded in the player;
      // the library is only what the user browses.
      _currentTrack = previousTrack;
      _queue = previousQueue;
    } else {
      _currentTrack = null;
      _queue = List.of(_library);
      _queueLoadedIntoService = false;
    }

    _ensurePlayerStateSubscription();

    if (_library.isEmpty) {
      debugPrint('[AudioPlayerBloc] No audio files found');
      emit(const AudioPlayerReady([]));
    } else {
      emit(AudioPlayerReady(
        _library,
        albums: _albums,
        artists: _artists,
      ));
    }

    if (previousTrack != null) {
      // The player is still alive: show the mini player again with the same
      // track, shuffle and repeat settings.
      emit(wasPlaying
          ? AudioPlayerPlaying(
              currentTrack: previousTrack,
              isShuffleEnabled: repository.isShuffleEnabled,
              loopMode: repository.loopMode,
            )
          : AudioPlayerPaused(
              currentTrack: previousTrack,
              isShuffleEnabled: repository.isShuffleEnabled,
              loopMode: repository.loopMode,
            ));
      unawaited(repository.cacheArtwork(_allTracks));
      return;
    }

    // Restore the last track on a fresh start, without starting playback.
    final savedTrackId = settings.state.lastTrackId;
    final savedPositionMs = settings.state.lastPositionMs;
    if (savedTrackId != null && _library.isNotEmpty) {
      final idx = _library.indexWhere((t) => t.id == savedTrackId);
      if (idx >= 0) {
        final track = _library[idx];
        _currentTrack = track;
        try {
          await _loadQueueIntoService();
          _ensurePlayerStateSubscription();
          await repository.prepareTrack(
            track,
            Duration(milliseconds: savedPositionMs),
          );
          emit(AudioPlayerPaused(currentTrack: track));
        } catch (e) {
          debugPrint('[AudioPlayerBloc] Restore error: $e');
        }
      }
    }

    unawaited(repository.cacheArtwork(_allTracks));
  }

  /// Replaces the playback queue and starts playing it.
  Future<void> _onPlayList(
      PlayListEvent event, Emitter<AudioPlayerState> emit) async {
    final tracks = _dedupTracks(event.tracks);
    if (tracks.isEmpty) return;

    _queue = tracks;
    _queueLoadedIntoService = false;

    final start = event.startWith ?? tracks.first;
    _currentTrack = start;

    try {
      await _loadQueueIntoService();
      if (event.shuffle) {
        await repository.setShuffleMode(true);
      }

      await repository.playTrack(start);

      // Shuffle may have moved the track to another slot; the track the
      // player reports is the one that is really playing. Only flip the UI
      // once the platform call succeeded, so a failure cannot look like
      // playback.
      final actual = repository.currentTrack;
      final now = actual != null && !_sameTrack(actual, start) ? actual : start;
      _currentTrack = now;
      emit(AudioPlayerPlaying(
        currentTrack: now,
        isShuffleEnabled: repository.isShuffleEnabled,
        loopMode: repository.loopMode,
      ));
    } catch (e) {
      debugPrint('[AudioPlayerBloc] PlayList error: $e');
      emit(AudioPlayerError(e.toString()));
    }
  }

  Future<void> _onUpdateShortTracksFilter(UpdateShortTracksFilterEvent event,
      Emitter<AudioPlayerState> emit) async {
    if (_allTracks.isEmpty) return;
    // Filtering only changes what the user sees. The queue and the playback
    // are left alone, so the music keeps playing.
    _library = _applyShortTrackFilter(_allTracks);

    final track = _currentTrack;
    final wasPlaying = state is AudioPlayerPlaying;

    emit(AudioPlayerReady(
      _library,
      albums: _albums,
      artists: _artists,
    ));

    // Keep the mini player showing the track that is playing.
    if (track != null) {
      emit(wasPlaying
          ? AudioPlayerPlaying(
              currentTrack: track,
              isShuffleEnabled: repository.isShuffleEnabled,
              loopMode: repository.loopMode,
            )
          : AudioPlayerPaused(
              currentTrack: track,
              isShuffleEnabled: repository.isShuffleEnabled,
              loopMode: repository.loopMode,
            ));
    }
  }

  Future<void> _loadQueueIntoService() async {
    if (_queueLoadedIntoService) return;
    if (_queue.isEmpty) return;
    // A new audio source starts unshuffled even when the player's shuffle mode
    // is still on. Keep the user's shuffle and repeat choices.
    final shuffle = repository.isShuffleEnabled;
    final loop = repository.loopMode;
    await repository.loadPlaylist(_queue);
    _queueLoadedIntoService = true;
    await repository.setLoopMode(loop);
    if (shuffle) {
      await repository.setShuffleMode(true);
    }
  }

  Future<void> _onPlayTrack(
      PlayTrackEvent event, Emitter<AudioPlayerState> emit) async {
    final cs = state;
    if (_library.isEmpty && _queue.isEmpty) {
      emit(const AudioPlayerError('No tracks available. Scan first.'));
      return;
    }

    // The track has to be in the queue. If it is not, the queue falls back to
    // the whole library.
    if (!_queueContains(event.track)) {
      _queue = List.of(_library);
      _queueLoadedIntoService = false;
    }
    if (!_queueContains(event.track)) {
      emit(const AudioPlayerError('Track is not in the library.'));
      return;
    }

    final track = _queue.firstWhere(
      (t) => _sameTrack(t, event.track),
    );

    final isSameTrack =
        _currentTrack != null && _sameTrack(_currentTrack!, track);
    final isCurrentlyPlayingSame = cs is AudioPlayerPlaying && isSameTrack;
    final isCurrentlyPausedSame = cs is AudioPlayerPaused && isSameTrack;

    if (isCurrentlyPlayingSame) return;

    if (isCurrentlyPausedSame) {
      _currentTrack = track;
      try {
        // If the queue had finished, restart the track instead of resuming
        // from a completed state.
        final processing = repository.audioPlayer?.processingState;
        if (processing == ProcessingState.completed) {
          await repository.seek(Duration.zero);
        }
        await repository.play();
        emit(AudioPlayerPlaying(
          currentTrack: track,
          isShuffleEnabled: repository.isShuffleEnabled,
          loopMode: repository.loopMode,
        ));
      } catch (e) {
        debugPrint('[AudioPlayerBloc] Resume error: $e');
        emit(AudioPlayerError(e.toString()));
      }
      return;
    }

    _currentTrack = track;

    try {
      await _loadQueueIntoService();
      _ensurePlayerStateSubscription();

      await repository.playTrack(track);
      // Only show "playing" after the platform accepted the track, so a
      // missing file cannot leave a fake playing state behind.
      emit(AudioPlayerPlaying(
        currentTrack: track,
        isShuffleEnabled: repository.isShuffleEnabled,
        loopMode: repository.loopMode,
      ));
      if (track.id != null) {
        settings.savePlaybackState(track.id!, 0);
      }
    } catch (e) {
      debugPrint('[AudioPlayerBloc] PlayTrack error: $e');
      emit(AudioPlayerError(e.toString()));
    }
  }

  Future<void> _onPauseTrack(
      PauseTrackEvent event, Emitter<AudioPlayerState> emit) async {
    final track = _currentTrack;
    if (track != null) {
      final posMs = repository.audioPlayer?.position.inMilliseconds ?? 0;
      if (track.id != null) {
        settings.savePlaybackState(track.id!, posMs);
      }
      emit(AudioPlayerPaused(
        currentTrack: track,
        isShuffleEnabled: repository.isShuffleEnabled,
        loopMode: repository.loopMode,
      ));
    } else {
      emit(const AudioPlayerStopped());
    }

    try {
      await repository.pause();
    } catch (e) {
      emit(AudioPlayerError(e.toString()));
    }
  }

  Future<void> _onResumeTrack(
      ResumeTrackEvent event, Emitter<AudioPlayerState> emit) async {
    final track = _currentTrack;
    if (track != null) {
      emit(AudioPlayerPlaying(
        currentTrack: track,
        isShuffleEnabled: repository.isShuffleEnabled,
        loopMode: repository.loopMode,
      ));
    }

    try {
      final processing = repository.audioPlayer?.processingState;
      if (processing == ProcessingState.completed) {
        await repository.seek(Duration.zero);
      }
      await repository.play();
    } catch (e) {
      emit(AudioPlayerError(e.toString()));
    }
  }

  Future<void> _onSkipToNext(
      SkipToNextEvent event, Emitter<AudioPlayerState> emit) async {
    if (_queue.isEmpty) return;
    try {
      await _loadQueueIntoService();
      _ensurePlayerStateSubscription();
      await repository.seekToNext();
    } catch (e) {
      debugPrint('[AudioPlayerBloc] Skip next error: $e');
    }
  }

  Future<void> _onSkipToPrevious(
      SkipToPreviousEvent event, Emitter<AudioPlayerState> emit) async {
    if (_queue.isEmpty) return;
    try {
      await _loadQueueIntoService();
      _ensurePlayerStateSubscription();
      await repository.seekToPrevious();
    } catch (e) {
      debugPrint('[AudioPlayerBloc] Skip previous error: $e');
    }
  }

  Future<void> _onSeekTo(
      SeekToEvent event, Emitter<AudioPlayerState> emit) async {
    try {
      await repository.seek(event.position);
    } catch (e) {
      emit(AudioPlayerError(e.toString()));
    }
  }

  Future<void> _onSetVolume(
      SetVolumeEvent event, Emitter<AudioPlayerState> emit) async {
    try {
      await repository.setVolume(event.volume);
    } catch (e) {
      emit(AudioPlayerError(e.toString()));
    }
  }

  Future<void> _onSetShuffleMode(
      SetShuffleModeEvent event, Emitter<AudioPlayerState> emit) async {
    try {
      // The queue has to be in the player before it can be shuffled.
      await _loadQueueIntoService();
      await repository.setShuffleMode(event.enabled);
      final track = _currentTrack;
      if (track != null) {
        final playing = repository.audioPlayer?.playing ?? false;
        if (playing) {
          emit(AudioPlayerPlaying(
            currentTrack: track,
            isShuffleEnabled: event.enabled,
            loopMode: repository.loopMode,
          ));
        } else {
          emit(AudioPlayerPaused(
            currentTrack: track,
            isShuffleEnabled: event.enabled,
            loopMode: repository.loopMode,
          ));
        }
      }
    } catch (e) {
      debugPrint('[AudioPlayerBloc] SetShuffleMode error: $e');
    }
  }

  Future<void> _onSetLoopMode(
      SetLoopModeEvent event, Emitter<AudioPlayerState> emit) async {
    try {
      await repository.setLoopMode(event.mode);
      final track = _currentTrack;
      if (track != null) {
        final playing = repository.audioPlayer?.playing ?? false;
        if (playing) {
          emit(AudioPlayerPlaying(
            currentTrack: track,
            isShuffleEnabled: repository.isShuffleEnabled,
            loopMode: event.mode,
          ));
        } else {
          emit(AudioPlayerPaused(
            currentTrack: track,
            isShuffleEnabled: repository.isShuffleEnabled,
            loopMode: event.mode,
          ));
        }
      }
    } catch (e) {
      debugPrint('[AudioPlayerBloc] SetLoopMode error: $e');
    }
  }

  Future<void> _onStopTrack(
      StopTrackEvent event, Emitter<AudioPlayerState> emit) async {
    try {
      await repository.stop();
      _currentTrack = null;
      settings.clearPlaybackState();
      emit(const AudioPlayerStopped());
    } catch (e) {
      emit(AudioPlayerError(e.toString()));
    }
  }

  Future<void> _onPlayerStateChanged(
      PlayerStateChangedEvent event, Emitter<AudioPlayerState> emit) async {
    final track = _currentTrack;
    if (track == null) return;

    final nowPlaying = event.state.playing;
    final isShuffle = repository.isShuffleEnabled;
    final loop = repository.loopMode;

    if (nowPlaying) {
      emit(AudioPlayerPlaying(
        currentTrack: track,
        isShuffleEnabled: isShuffle,
        loopMode: loop,
      ));
    } else {
      final processing = event.state.processingState;
      final stopped = processing == ProcessingState.idle ||
          processing == ProcessingState.completed;
      if (stopped) {
        if (processing == ProcessingState.completed) {
          // The queue ended. Show the play button again instead of a pause
          // button that does nothing.
          if (track.id != null) {
            settings.savePlaybackState(track.id!, 0);
          }
          emit(AudioPlayerPaused(
            currentTrack: track,
            isShuffleEnabled: isShuffle,
            loopMode: loop,
          ));
        }
        return;
      }
      final posMs = repository.audioPlayer?.position.inMilliseconds ?? 0;
      if (track.id != null) {
        settings.savePlaybackState(track.id!, posMs);
      }
      emit(AudioPlayerPaused(
        currentTrack: track,
        isShuffleEnabled: isShuffle,
        loopMode: loop,
      ));
    }
  }

  @override
  Future<void> close() {
    _playerStateSub?.cancel();
    _currentIndexSub?.cancel();
    _shuffleModeSub?.cancel();
    _playerStateSubActive = false;
    return super.close();
  }
}
