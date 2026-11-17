# Audio Player Playlist System - Implementation Guide

## Overview
The playlist system creates an ordered list of songs from the available tracks. When a user selects a song to play, the sorted tracks become the "current playlist", and forward/backward buttons navigate through this list in order.

---

## How the Playlist Works

### 1. **Sorted Tracks as Playlist** (`_sortedTracks`)
```dart
// In _HomePageState
List<Track> _sortedTracks = [];

// When tracks are ready:
if (state is AudioPlayerReady) {
  _availableTracks = state.availableTracks;
  
  // Create sorted playlist (alphabetically by title)
  _sortedTracks = List<Track>.from(_availableTracks)
    ..sort((a, b) => 
        a.title?.toLowerCase()
            .compareTo(b.title?.toLowerCase() ?? '') ?? 0);
}
```

**What happens:**
- Fetches all available tracks from the audio repository
- Creates a sorted copy (alphabetically by title)
- This sorted list becomes the "current playlist"
- All next/previous navigation happens within this list

---

### 2. **Playing a Track**
When a user taps a track in the list:
```dart
ListTile(
  onTap: () {
    context.read<AudioPlayerBloc>()
        .add(PlayTrackEvent(track));
  },
)
```

**What the BLoC does:**
- Stores the current track (`_currentTrack` in BLoC)
- The BLoC needs to also remember the **index** of this track in the sorted list
- This index is used for next/previous navigation

---

### 3. **Forward/Backward Navigation** (Skip Next/Previous)

#### Problem with Current Implementation:
The BLoC's skip methods try to access a `currentIndex` property that doesn't exist:
```dart
Future<void> _onSkipToNext(...) async {
  final idx = (repository as dynamic).currentIndex as int?;
  if (idx != null) {
    await repository.playTrackAtIndex(idx + 1);
  }
}
```

#### Solution: Track Index in the BLoC

**Step 1: Add a `_currentPlaylistIndex` variable to the BLoC**
```dart
class AudioPlayerBloc extends Bloc<AudioPlayerEvent, AudioPlayerState> {
  final AudioRepository repository;
  Track? _currentTrack;
  int _currentPlaylistIndex = -1;  // Track position in playlist
  List<Track> _currentPlaylist = [];  // Store current playlist
  
  // ... rest of code
}
```

**Step 2: Update `PlayTrackEvent` handler to find and store the index**
```dart
Future<void> _onPlayTrack(
    PlayTrackEvent event, Emitter<AudioPlayerState> emit) async {
  try {
    final track = event.track;
    
    // Find index of track in playlist (from home page)
    // NOTE: You'll need to pass the playlist to the BLoC
    int trackIndex = _currentPlaylist.indexWhere((t) => t.id == track.id);
    
    _currentTrack = track;
    _currentPlaylistIndex = trackIndex;  // Store the index
    
    // Play the track
    await repository.play(track);
    
    _subscribeStreams();
    // ... emit states
  } catch (e) {
    // error handling
  }
}
```

**Step 3: Implement skip next/previous using the index**
```dart
Future<void> _onSkipToNext(
    SkipToNextEvent event, Emitter<AudioPlayerState> emit) async {
  try {
    if (_currentPlaylistIndex >= 0 && 
        _currentPlaylistIndex < _currentPlaylist.length - 1) {
      
      // Get next track
      final nextTrack = _currentPlaylist[_currentPlaylistIndex + 1];
      _currentPlaylistIndex++;
      
      // Play it
      await repository.play(nextTrack);
      _currentTrack = nextTrack;
      // emit playing state...
    }
  } catch (e) {
    emit(AudioPlayerError(e.toString()));
  }
}

Future<void> _onSkipToPrevious(
    SkipToPreviousEvent event, Emitter<AudioPlayerState> emit) async {
  try {
    if (_currentPlaylistIndex > 0) {
      
      // Get previous track
      final prevTrack = _currentPlaylist[_currentPlaylistIndex - 1];
      _currentPlaylistIndex--;
      
      // Play it
      await repository.play(prevTrack);
      _currentTrack = prevTrack;
      // emit playing state...
    }
  } catch (e) {
    emit(AudioPlayerError(e.toString()));
  }
}
```

---

## Step-by-Step Implementation

### Phase 1: Pass Playlist to BLoC (Add New Event)
```dart
// Create a new event to set the current playlist
class SetCurrentPlaylistEvent extends AudioPlayerEvent {
  final List<Track> playlist;
  const SetCurrentPlaylistEvent(this.playlist);
}
```

### Phase 2: Update Home Page
When tracks are ready, pass them to the BLoC:
```dart
if (state is AudioPlayerReady) {
  _availableTracks = state.availableTracks;
  _sortedTracks = List<Track>.from(_availableTracks)
    ..sort((a, b) => 
        a.title?.toLowerCase()
            .compareTo(b.title?.toLowerCase() ?? '') ?? 0);
  
  // Tell the BLoC about the current playlist
  context.read<AudioPlayerBloc>()
      .add(SetCurrentPlaylistEvent(_sortedTracks));
}
```

### Phase 3: Update BLoC
Handle the new event and fix skip navigation:
```dart
AudioPlayerBloc() : super(const AudioPlayerInitial()) {
  // ... existing handlers
  on<SetCurrentPlaylistEvent>(_onSetCurrentPlaylist);
  on<SkipToNextEvent>(_onSkipToNext);  // Update this
  on<SkipToPreviousEvent>(_onSkipToPrevious);  // Update this
}

Future<void> _onSetCurrentPlaylist(
    SetCurrentPlaylistEvent event, Emitter<AudioPlayerState> emit) async {
  _currentPlaylist = event.playlist;
}
```

---

## Current UI Features

### Mini Player (Bottom Bar)
- Shows current track title/artist
- Progress bar with real-time update
- Play/pause button
- Tap to open full player modal

### Full Player Modal
- Large track info display
- Full-width seekable progress slider
- Time display (current / duration)
- Skip Previous / Play-Pause / Skip Next buttons
- Draggable to resize/dismiss

### List Highlighting
- Currently playing track is highlighted in the list
- Easy visual feedback of what's playing

---

## UI/UX Improvements You Can Add

### 1. **Loop Modes** (Repeat One, Repeat All, No Repeat)
```dart
enum LoopMode { off, one, all }

// In BLoC:
LoopMode _loopMode = LoopMode.off;

// When track finishes (listen to player state):
if (playerFinished) {
  if (_loopMode == LoopMode.one) {
    await repository.play(_currentTrack);  // Replay same
  } else if (_loopMode == LoopMode.all && _currentPlaylistIndex < last) {
    add(SkipToNextEvent());  // Play next
  } else if (_loopMode == LoopMode.all) {
    // Go back to first
    _currentPlaylistIndex = 0;
    await repository.play(_currentPlaylist[0]);
  }
}
```

### 2. **Shuffle Mode**
```dart
bool _isShuffled = false;

List<Track> _getPlaylist() {
  if (_isShuffled) {
    return _currentPlaylist..shuffle();
  }
  return _currentPlaylist;
}
```

### 3. **Queue/Up Next Display**
```dart
// Show next 3-5 songs after current in the modal
if (_currentPlaylistIndex + 1 < _currentPlaylist.length) {
  // Display upcoming tracks
}
```

---

## Testing the Playlist

1. **Start the app** → All songs appear in sorted list
2. **Tap a song** → Mini-player shows at bottom
3. **Tap "Next"** → Next song in alphabetical order plays
4. **Tap "Previous"** → Previous song plays
5. **Tap mini-player** → Full player modal opens
6. **Drag mini-player** → Drag to resize or dismiss

---

## File Structure
```
lib/
├── presentation/
│   ├── pages/
│   │   ├── home_page.dart (main list + mini-player)
│   │   └── player_page.dart (full player view)
│   ├── widgets/
│   │   └── mini_player.dart (reusable mini-player)
│   └── bloc/
│       ├── audio_player_bloc.dart (playlist logic)
│       ├── audio_player_event.dart (events)
│       └── audio_player_state.dart (states)
└── domain/
    └── entities/
        └── track.dart (Track model)
```

---

## Next Steps

1. **Implement `SetCurrentPlaylistEvent`** in the BLoC
2. **Fix skip navigation** to use playlist index
3. **Add loop mode button** in full player
4. **Add shuffle toggle**
5. **Display "Up Next"** queue in full player
6. **Add auto-play next** when current track finishes

---

## Questions?
- Playlist = sorted list of tracks (currently alphabetical, can change to date/artist/etc)
- Current index = where we are in the playlist
- Skip = move index ±1 and play that track
- Mini-player = quick control without leaving list
- Full player = detailed view with progress seeking
