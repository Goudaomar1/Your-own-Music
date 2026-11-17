# 🎵 Audio Player — Session Review & Feature Intake

> **How to use this file:** Read it, then **type your answers directly below each question** (replace the `> _..._` placeholder lines). Save. On our next session I'll read this file and use your answers as the plan.

---

## 📱 1. App Brief

A local, offline **music player for Android** built with Flutter. It scans the device's MediaStore (using `on_audio_query`) and organizes the library into **Tracks / Folders / Albums / Artists / Playlists**. Playback runs through `just_audio` + `just_audio_background`, so music keeps playing in the background with a lock-screen + notification player (including embedded album art). Everything is fully **local — no accounts, no network**.

**Core features today:**
| Area | What it does |
|---|---|
| Library | Tracks, Folders, Albums, Artists, Playlists (persisted locally) |
| Playback | Play/pause/seek/skip, shuffle, repeat (all/one), playlist queue |
| Mini player | Blurred-artwork strip with neon progress bar — visible on **every** screen |
| Now Playing | Artwork blurred into the background, scrimmed per theme, draggable sheet |
| Background | Notification + lock-screen controls with album art |
| Resilience | Pull-to-refresh everywhere; folders/albums/artists never "lose" the library |
| Persistence | Last played track + position restored on app reopen |
| Themes | Dark / Light / System — bold "neon" violet→pink→cyan identity |
| Icon | Custom neon-M launcher icon (adaptive) |

**Theme identity:** neon violet `#5B4BFF`, pink `#E91EC4`, cyan `#00B8D4`, deep navy `#02164B`. Inspired by XMusic / InShot.

---

## 📝 2. Compact Session Summary — What We Did

### This session (most recent)
1. **Fixed mini player missing on detail screens** — extracted `NowPlayingSheet` into its own file + built a reusable `MiniPlayerBar` widget; it now shows on Tracks, Folders, Albums, Artists, Playlist detail, and every pushed track-list page, as long as a song is loaded.
2. **Fixed "library not loaded yet" after refresh/playback** — root cause was views only reading tracks from the `AudioPlayerReady` state. Added state-independent getters on `AudioPlayerBloc` (`availableTracks`, `albums`, `artists`) so Folders/Albums/Artists/Playlist-detail keep showing content during refresh, playback, or pause. Home also stopped swapping to a full-screen spinner once content exists.

### Earlier in this project
- Clean architecture rewrite: `domain` / `data` / `presentation(bloc) / core(di, utils)` with `flutter_bloc` + `get_it`.
- Playlists stored via `sqflite` + `HydratedBloc` (survive restarts).
- Fixed original bugs: duplicate tracks, `.temp`/0-byte files, broken thumbnails, empty drawer, bad mini player.
- Neon light/dark/system themes with themed mini player + Now Playing sheet.
- Sub-minute track filter (Settings toggle, default off).
- Artwork cache pipeline → notification/lock-screen album art (`artUri` + `preloadArtwork`).
- Volume booster **removed** (planned as a later feature).
- Track + position persistence (reopen → resumed & paused, ready to play).
- Launcher icon generation (custom neon-M app icon).
- 7 unit tests passing, `flutter analyze` clean.

---

## ❓ 3. Feature Questions — Answer These For Next Session

> Paste/edit your answer under each. Feel free to add your own questions too.

**Q1. Shuffle & Repeat on the mini player** — currently the mini player only has prev/play/next. Should shuffle/repeat appear there too, or stay in the Now Playing sheet?
> _My answer: ..._

**Q2. Equalizer / Boost** — you removed the volume booster earlier. Do you want it back now (with a slider on the Now Playing sheet), and/or a real 10-band equalizer?
> _My answer: ..._

**Q3. Sleep timer** — "stop playing after X minutes". Useful for night listening. In or out?
> _My answer: ..._

**Q4. Search** — global search bar (tracks/albums/artists/folders) pinned at the top of the home screen? Or per-tab search?
> _My answer: ..._

**Q5. Queue / "Play next"** — a visible Up-Next queue sheet (like Spotify) reachable from the Now Playing screen. In or out?
> _My answer: ..._

**Q6. Lyrics** — auto-scrolling local `.lrc` lyrics if present next to the song files. Nice-to-have or skip?
> _My answer: ..._

**Q7. Onboarding / permissions** — a friendly first-launch screen that asks for storage permission and explains the app. Worth it now?
> _My answer: ..._

**Q8. What's your #1 pain point with the app right now?** (the thing that annoys you most in daily use)
> _My answer: ..._

**Q9. What's your #1 *wow* feature you want next?** (the thing you'd demo to friends)
> _My answer: ..._

---

## 🔍 4. Review Of Known Issues & Risks

| # | Item | Status / Notes |
|---|---|---|
| 1 | **Album art for songs without embedded art** | Folders show placeholder; MediaStore art may be missing for some files — acceptable, but a folder-artwork fallback is possible. |
| 2 | **Now Playing artwork still uses `QueryArtworkWidget`** (live query) while mini player uses the cached file | Consistent enough; could switch sheet to cached art for speed. |
| 3 | **Refresh = full re-scan** of MediaStore (albums + artists + tracks + artwork cache) | Fine on small libraries; slow on huge ones. Could debounce or cache. |
| 4 | **Saved position restores as paused** | Intentional (user control) — confirm that's the desired behavior. |
| 5 | **`flutter test` coverage** | Only domain-layer tests (7). Bloc/UI untested. Adding 2-3 bloc tests is cheap insurance. |
| 6 | **Emmulator/device warnings (Gradle/AGP)** | Flutter warns Gradle 8.14.3 / AGP 8.11.1 will need upgrading; not urgent. |
| 7 | **Notification artwork** on songs with copyrighted/no-embedded art | Falls back to app icon — fine. |

---

## 🚀 5. Enhancement Wishlist (tick what you want)

- [ ] **Sleep timer**
- [ ] **Real equalizer (10-band)**
- [ ] **Volume booster slider**
- [ ] **Global search**
- [ ] **Queue / Up-Next sheet**
- [ ] **Collapsed Now Playing thumb strip in Lists** (currently full-size artwork only)
- [ ] **Folder artwork fallback** (folder icon colored per first track's dominant color)
- [ ] **Per-song "dominant color" accents** (progress bar tinted to the album — we deliberately deferred this)
- [ ] **Playback speed** (0.5×–2×) — repository already supports `setSpeed`
- [ ] **Gapless / crossfade**
- [ ] **M3F-backed playlists import/export**
- [ ] **Android 13+ notification permission flow polish**
- [ ] **Favorites ♥ smart playlist**
- [ ] **Most played / Recently added auto-playlists**
- [ ] **Long-press track → "Play next"**
- [ ] **Folder/Album shuffle CTA on detail pages** (folders list has none today)
- [ ] **Widget (home-screen)** — out of scope likely, but noted
- [ ] **Landscape/tablet layout polish**
- [ ] **Better empty/error states with artwork**
- [ ] **Haptics on skip/play**
- [ ] **Your own idea** → (write here)

---

## 📌 6. Quick Checkpoints Before Shipping A Release

- [ ] `flutter analyze` clean
- [ ] `flutter test` green
- [ ] `flutter build apk --release` builds
- [ ] Notification works on locked screen (Android 13+ permission granted)
- [ ] Pull-to-refresh on all 4 tabs without data loss
- [ ] App reopen restores last track + position
- [ ] Dark & light themes both look intentional on every screen

---

> **Session complete — your answers below are the next session's plan.**