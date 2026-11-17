# How to Add Full Playlist Support with Working Next/Previous

## Current Issue

Right now, the forward/backward buttons exist but may not work perfectly because the BLoC doesn't properly track which song is at which position in the playlist.

---

## The Fix: 4-Step Implementation

### Step 1: Update the AudioPlayerBloc Constructor

**File:** `lib/presentation/bloc/audio_player_bloc.dart`

Add these two variables at the top of the class:

```dart
class AudioPlayerBloc extends Bloc<AudioPlayerEvent, AudioPlayerState> {
  final AudioRepository repository;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration?>? _durationSub;
  
  Track? _currentTrack;
  Duration _currentDuration = Duration.zero;
  
  // ADD THESE TWO LINES:
  int _currentPlaylistIndex = -1;        // Track position in playlist
  List<Track> _currentPlaylist = [];      // Store the playlist
  
  // ... rest of code
}
```

---

### Step 2: Create New BLoC Event

**File:** `lib/presentation/bloc/audio_player_event.dart`

Add a new event class:

```dart
class SetCurrentPlaylistEvent extends AudioPlayerEvent {
  final List<Track> playlist;
  const SetCurrentPlaylistEvent(this.playlist);
}
```

---

### Step 3: Handle the New Event in BLoC

**File:** `lib/presentation/bloc/audio_player_bloc.dart`

In the `AudioPlayerBloc()` constructor, add this line with the other `on<>` handlers:

```dart
AudioPlayerBloc({required this.repository}) : super(const AudioPlayerInitial()) {
  on<InitializeAppEvent>(_onInitializeApp);
  on<PlayTrackEvent>(_onPlayTrack);
  on<PauseTrackEvent>(_onPauseTrack);
  on<ResumeTrackEvent>(_onResumeTrack);
  on<SkipToNextEvent>(_onSkipToNext);
  on<SkipToPreviousEvent>(_onSkipToPrevious);
  on<SeekToEvent>(_onSeekTo);
  on<SetVolumeEvent>(_onSetVolume);
  on<StopTrackEvent>(_onStopTrack);
  on<InitializePlayerEvent>(_onInitializePlayer);
  
  // ADD THIS LINE:
  on<SetCurrentPlaylistEvent>(_onSetCurrentPlaylist);
  
  on<PositionChangedEvent>(_onPositionChanged);
  on<DurationChangedEvent>(_onDurationChanged);
  on<PlayerStateChangedEvent>(_onPlayerStateChanged);
}
```

Then add the handler method (add this anywhere in the class body, maybe before `_onPlayTrack`):

```dart
Future<void> _onSetCurrentPlaylist(
    SetCurrentPlaylistEvent event, Emitter<AudioPlayerState> emit) async {
  _currentPlaylist = event.playlist;
  print('[AudioPlayerBloc] Playlist set with ${event.playlist.length} tracks');
}
```

---

### Step 4: Fix PlayTrackEvent to Track Index

**File:** `lib/presentation/bloc/audio_player_bloc.dart`

Find the `_onPlayTrack` method and update it to store the track's position in the playlist:

```dart
Future<void> _onPlayTrack(
    PlayTrackEvent event, Emitter<AudioPlayerState> emit) async {
  try {
    emit(const AudioPlayerLoading());
    
    final track = event.track;
    
    // Find the index of this track in the current playlist
    int trackIndex = _currentPlaylist.indexWhere((t) => t.id == track.id);
    if (trackIndex == -1) {
      // If track not in playlist, search by title (fallback)
      trackIndex = _currentPlaylist.indexWhere(
          (t) => t.title?.toLowerCase() == track.title?.toLowerCase());
    }
    
    _currentTrack = track;
    _currentPlaylistIndex = trackIndex >= 0 ? trackIndex : 0;
    
    print(
        '[AudioPlayerBloc] Playing track: ${track.title} at index $_currentPlaylistIndex');
    
    await repository.play(track);
    _subscribeStreams();
    
    emit(AudioPlayerPlaying(
        currentTrack: track, position: Duration.zero, duration: _currentDuration));
  } catch (e) {
    emit(AudioPlayerError('Error playing track: $e'));
  }
}
```

---

### Step 5: Rewrite Skip Next/Previous Methods

**File:** `lib/presentation/bloc/audio_player_bloc.dart`

Replace the existing `_onSkipToNext` and `_onSkipToPrevious` methods:

```dart
Future<void> _onSkipToNext(
    SkipToNextEvent event, Emitter<AudioPlayerState> emit) async {
  try {
    // Check if there's a next track
    if (_currentPlaylistIndex >= 0 &&
        _currentPlaylistIndex < _currentPlaylist.length - 1) {
      
      // Get the next track
      final nextTrack = _currentPlaylist[_currentPlaylistIndex + 1];
      
      // Update index
      _currentPlaylistIndex++;
      _currentTrack = nextTrack;
      
      print('[AudioPlayerBloc] Skipping to next: ${nextTrack.title}');
      
      // Play it
      await repository.play(nextTrack);
      
      // Emit playing state
      emit(AudioPlayerPlaying(
          currentTrack: nextTrack,
          position: Duration.zero,
          duration: _currentDuration));
    } else if (_currentPlaylistIndex == _currentPlaylist.length - 1) {
      // At the end of playlist - optionally loop back to start
      print('[AudioPlayerBloc] Reached end of playlist');
      // Uncomment below to loop back to first song:
      // _currentPlaylistIndex = 0;
      // final firstTrack = _currentPlaylist[0];
      // await repository.play(firstTrack);
    }
  } catch (e) {
    print('[AudioPlayerBloc] Error skipping to next: $e');
    emit(AudioPlayerError('Error skipping track: $e'));
  }
}

Future<void> _onSkipToPrevious(
    SkipToPreviousEvent event, Emitter<AudioPlayerState> emit) async {
  try {
    // Check if there's a previous track
    if (_currentPlaylistIndex > 0) {
      
      // Get the previous track
      final prevTrack = _currentPlaylist[_currentPlaylistIndex - 1];
      
      // Update index
      _currentPlaylistIndex--;
      _currentTrack = prevTrack;
      
      print('[AudioPlayerBloc] Skipping to previous: ${prevTrack.title}');
      
      // Play it
      await repository.play(prevTrack);
      
      // Emit playing state
      emit(AudioPlayerPlaying(
          currentTrack: prevTrack,
          position: Duration.zero,
          duration: _currentDuration));
    } else {
      print('[AudioPlayerBloc] Already at start of playlist');
    }
  } catch (e) {
    print('[AudioPlayerBloc] Error skipping to previous: $e');
    emit(AudioPlayerError('Error skipping track: $e'));
  }
}
```

---

### Step 6: Update Home Page to Send Playlist to BLoC

**File:** `lib/presentation/pages/home_page.dart`

Find where you cache the tracks (around line 80-90), and add this:

```dart
// Cache available tracks when ready so we can keep showing the list
if (state is AudioPlayerReady) {
  _availableTracks = state.availableTracks;
  
  // Create sorted playlist
  _sortedTracks = List<Track>.from(_availableTracks)
    ..sort((a, b) =>
        a.title?.toLowerCase()
            .compareTo(b.title?.toLowerCase() ?? '') ?? 0);
  
  // ADD THESE 2 LINES - Tell the BLoC about the playlist:
  context
      .read<AudioPlayerBloc>()
      .add(SetCurrentPlaylistEvent(_sortedTracks));
}
```

---

## Summary of Changes

| File | Change |
|------|--------|
| `audio_player_bloc.dart` | Add `_currentPlaylistIndex` and `_currentPlaylist` variables |
| `audio_player_bloc.dart` | Add handler for `SetCurrentPlaylistEvent` |
| `audio_player_bloc.dart` | Update `_onPlayTrack` to find track index |
| `audio_player_bloc.dart` | Rewrite `_onSkipToNext` to use index |
| `audio_player_bloc.dart` | Rewrite `_onSkipToPrevious` to use index |
| `audio_player_event.dart` | Add `SetCurrentPlaylistEvent` class |
| `home_page.dart` | Send playlist to BLoC when tracks load |

---

## Testing After Changes

1. **Open app** → loads songs
2. **Tap Song C** → plays it
3. **Tap Next** → plays Song D (next in sorted list)
4. **Tap Next again** → plays Song E
5. **Tap Previous** → plays Song D again
6. **Tap Previous again** → plays Song C
7. **At Song A, tap Previous** → nothing happens (already at start)
8. **At Song E, tap Next** → nothing happens (already at end, unless you added loop)

---

## Optional: Add Auto-Play Next When Song Finishes

When a song finishes, automatically play the next one:

```dart
// In _onPlayerStateChanged method:
Future<void> _onPlayerStateChanged(
    PlayerStateChangedEvent event, Emitter<AudioPlayerState> emit) async {
  // Check if player has finished
  if (event.state.processingState == ProcessingState.completed) {
    // Automatically play next track
    print('[AudioPlayerBloc] Track finished, playing next...');
    add(const SkipToNextEvent());
  }
}
```

---

## Optional: Add Loop Modes

```dart
enum LoopMode { off, one, all }

class AudioPlayerBloc extends Bloc<...> {
  LoopMode _loopMode = LoopMode.all;  // Add this
  
  // ... in _onPlayerStateChanged:
  if (event.state.processingState == ProcessingState.completed) {
    if (_loopMode == LoopMode.one) {
      // Replay current track
      await repository.play(_currentTrack!);
    } else if (_loopMode == LoopMode.all) {
      // Play next, or loop to start if at end
      if (_currentPlaylistIndex >= _currentPlaylist.length - 1) {
        _currentPlaylistIndex = 0;
        await repository.play(_currentPlaylist[0]);
      } else {
        add(const SkipToNextEvent());
      }
    }
    // LoopMode.off - do nothing (stop after last song)
  }
}
```

---

## Troubleshooting

**Next/Previous buttons don't work?**
- Check that playlist was passed to BLoC (check console for `Playlist set with...` message)
- Check that track index is found (look for `Playing track: ... at index X`)

**Songs play but wrong order?**
- Playlist is sorted by title. To change order, modify the sort in home_page.dart:
  ```dart
  ..sort((a, b) => a.duration?.compareTo(b.duration ?? Duration.zero) ?? 0)
  // ^^ This would sort by duration instead of title
  ```

**App crashes when skipping?**
- Playlist might be empty. Add null checks in skip methods.

---

## You're Done! 🎉

Your app now has:
✅ Working next/previous buttons
✅ Proper playlist tracking
✅ Correct track order navigation
✅ Ready for loop/shuffle modes

Next features to add: shuffle, repeat, queue display, search.
