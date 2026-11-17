# Quick Visual Guide - How the UI Works Now

## Screen 1: Song List with Mini Player

```
┌─────────────────────────────┐
│  Audio Player         ☰  🔄 │  ← Drawer (menu) + Refresh
├─────────────────────────────┤
│                             │
│  🎵 Song A (5.2 MB)         │  ← Normal track
│  🎵 Song B (3.1 MB)  ← BLUE │  ← Playing (highlighted)
│  🎵 Song C (6.8 MB)         │  ← Normal track
│  🎵 Song D (4.2 MB)         │
│  🎵 Song E (7.1 MB)         │
│                             │
├─────────────────────────────┤
│▓▓▓▓▓▓▓░░░░░░░░░░░░░░░░ (progress bar)
│🎵 Song B        0:45 ⏸     │  ← Mini Player at bottom
└─────────────────────────────┘
   (Tap anywhere to expand)
```

**What you see:**
- Song list with all tracks sorted alphabetically
- Currently playing song highlighted in light blue
- Mini-player stuck at bottom with:
  - Progress bar (shows how far into song)
  - Song title
  - Play/pause button

---

## Screen 2: Full Player Modal (When Mini Player Tapped)

```
┌─────────────────────────────┐
│        ─ ─ ─                │  ← Drag handle (swipe down to close)
│                             │
│    Song B by Artist         │  ← Track info
│                             │
│                             │
│ ▭▭▭▭▭▭▭▭░░░░░░░░░░░░░░░░░ │  ← Full seekable progress bar
│ 0:45 ────────────────── 3:25│  ← Time (current / total)
│                             │
│  ⏮   ⏸   ⏭               │  ← Controls (Previous / Play-Pause / Next)
│                             │
│                             │
└─────────────────────────────┘
```

**What you can do:**
- Drag the handle at top down → closes back to mini-player
- Drag sides/top → resize the modal
- Tap play/pause button → pause/resume
- Tap forward button (⏭) → play next song in list
- Tap backward button (⏮) → play previous song in list
- Drag progress bar → jump to any time in the song

---

## Screen 3: Drawer Menu (Tap Hamburger ☰)

```
┌──────────────────┐
│ Menu             │  ← Header
├──────────────────┤
│ • Placeholder    │  ← Menu items (for future)
│   menu item      │
│                  │
│                  │
└──────────────────┘
```

**Currently:** Just a placeholder. Add your menu items here later.

---

## How Playlist Navigation Works

### Scenario 1: User Taps Song C
```
Before:                    After tapping Song C:
1. Song A   (plays)  →     1. Song A
2. Song B            →     2. Song B
3. Song C            →     3. Song C   (NOW PLAYS) ← Index = 2
4. Song D            →     4. Song D
5. Song E            →     5. Song E
```

### Scenario 2: User Taps Next (⏭)
```
Current: Song C (Index 2)
Tap Next button
↓
Index moves to 3
↓
Song D plays
```

### Scenario 3: User Taps Previous (⏮)
```
Current: Song D (Index 3)
Tap Previous button
↓
Index moves to 2
↓
Song C plays again
```

---

## File Structure After Changes

```
lib/
├── presentation/
│   ├── pages/
│   │   ├── home_page.dart         (UPDATED - uses mini-player)
│   │   └── player_page.dart       (unchanged for now)
│   │
│   ├── widgets/
│   │   ├── mini_player.dart       (NEW - reusable component)
│   │   └── player_controls.dart   (existing)
│   │
│   └── bloc/
│       ├── audio_player_bloc.dart
│       ├── audio_player_event.dart
│       └── audio_player_state.dart
│
└── domain/
    └── entities/
        └── track.dart             (Song data model)
```

---

## Button Functions Reference

### Mini Player Controls
```
┌─────────────────────────┐
│ 🎵 Song Name            │
│    Artist Name     ⏸    │  ← Play/Pause
│▓▓▓░░░░░░░░░░░░░░░░░    │  ← Progress
└─────────────────────────┘
```

- **Tap Anywhere** → Opens full player
- **⏸ Button** → Pause (or ▶ if paused)

### Full Player Controls
```
      ⏮  ⏸  ⏭
      │  │  │
   Back Pause Next
   Song Ctrl  Song
```

- **⏮ (Previous)** → Plays previous song in list
- **⏸ (Pause)** or **▶ (Play)** → Pause/resume current song
- **⏭ (Next)** → Plays next song in list
- **Progress Bar** → Tap to jump to time, or drag to seek

### List Controls
```
┌─────────────────────────┐
│ Audio Player      ☰  🔄 │
├─────────────────────────┤
          ↓      ↓
       Drawer  Refresh
```

- **☰ (Hamburger)** → Open menu drawer
- **🔄 (Refresh)** → Rescan songs on device

---

## Playlist = Sorted Track List

```
Music Library:
  Song E.mp3 (7.1 MB)
  Song A.mp3 (5.2 MB)
  Song C.mp3 (6.8 MB)
  Song B.mp3 (3.1 MB)
  Song D.mp3 (4.2 MB)

        ↓ Sort alphabetically

Playlist (sorted order):
  0. Song A.mp3 ← Index 0
  1. Song B.mp3 ← Index 1 (current)
  2. Song C.mp3 ← Index 2
  3. Song D.mp3 ← Index 3
  4. Song E.mp3 ← Index 4

When user taps "Next":
  Current Index: 1 → 2
  Plays: Song C.mp3
```

---

## Test Checklist

- [ ] Open app → see list of songs (A-Z)
- [ ] Tap a song → mini-player appears at bottom
- [ ] Mini-player shows progress bar → changes as song plays
- [ ] Tap mini-player → full player opens
- [ ] Drag full player down → closes back to mini
- [ ] Tap ⏸ button → song pauses (button shows ▶)
- [ ] Tap ▶ button → song resumes (button shows ⏸)
- [ ] Tap ⏭ button → next song plays (in alphabetical order)
- [ ] Tap ⏮ button → previous song plays
- [ ] Tap hamburger ☰ → drawer menu appears
- [ ] Tap list item while playing → switches to that song
- [ ] That song gets highlighted in blue

---

## Performance Notes

✅ **Minimal performance impact**
- Mini-player widget is lightweight (~80 lines)
- Tracks list is cached (not re-fetched on every rebuild)
- Progress updates use BLoC streams (efficient)
- No heavy computations

✅ **Smooth animations**
- Modal opens with smooth transition
- Progress bar updates in real-time
- Button presses are immediate

---

## Next Enhancement Ideas

1. **Loop & Shuffle buttons** in full player
2. **Queue/Up Next** display below current track
3. **Search bar** to find songs
4. **Filter by Artist/Album**
5. **Favorites/Playlist creation**
6. **Album art display** when available
7. **Dark mode support**

---

For detailed implementation guide on the playlist system, see: `PLAYLIST_GUIDE.md`
