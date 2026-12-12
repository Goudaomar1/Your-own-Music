# Your Own Music

An offline Android music player built with Flutter. Browse music already on your device, build playlists, and control playback from the lock screen or headset. Rescanning the library leaves the current playback queue intact.

**Start here:** [Run the app](#getting-started) · [How playback works](#playback-model) · [Tests and coverage](#testing-and-quality-gates) · [Permissions and privacy](#privacy-by-construction)

## Table of contents

- [Why this exists](#why-this-exists)
- [Feature set](#feature-set)
- [Architecture](#architecture)
- [Playback model](#playback-model)
- [Data flow and persistence](#data-flow-and-persistence)
- [Artwork pipeline](#artwork-pipeline)
- [Tech stack](#tech-stack)
- [Project layout](#project-layout)
- [Getting started](#getting-started)
- [Testing and quality gates](#testing-and-quality-gates)
- [Build and release](#build-and-release)
- [Tooling](#tooling)
- [Privacy by construction](#privacy-by-construction)
- [Platform](#platform)
- [Project status](#project-status)


---

## Why this exists

Most players are streaming clients with a local cache. This one is the opposite: the media store is the database, every byte is already on disk, and the app owns only its queue, its playlists and a small artwork cache. That constraint drives the whole design:

| Principle | Implementation |
| --- | --- |
| **Offline by construction** | The app plays local files without an account or a streaming backend. |
| **Playback survives rescans** | The playing queue is owned by the player, not by the browsable library. A refresh cannot stop or blank the player. |
| **Single writer** | Only `AudioPlayerService` talks to `just_audio`. Everything else goes through `AudioRepository`. |
| **Persist intent, not state** | Theme, sort, filters, playlists and the last playback position are hydrated; the player state itself is rebuilt. |
| **Testable boot** | Every startup step (storage, background audio, audio session, DI, artwork) is injectable. |

---

## Feature set

### Library

- **Media-store scanning** via `on_audio_query`, sorted by date added, then alphabetized by title.
- **Four browse surfaces**: track list, folders (derived by file path), album grid and artist grid.
- **Contextual queues**: tapping a track inside a folder, album, artist or playlist plays *that list* as the queue.
- **Fast sanitization**: drops zero-duration/zero-size entries, temp-file extensions (`.tmp`, `.part`, `.crdownload`, …), and de-duplicates case-insensitively by path.
- **Short-clip filter**: tracks under 60 seconds (ringtones, voice notes) are hidden by default and can be revealed in Settings.
- **Pull-to-refresh** on every library surface, with a non-destructive rescan.

### Playback

- **`just_audio` engine** with a concatenating queue, gapless index seeking and stream-driven UI.
- **Background playback** through `just_audio_background`: media notification, lock-screen controls, headset buttons.
- **Audio-focus discipline** via `audio_session`: calls and other takeovers pause playback; transient ducks (navigation prompts) are allowed through.
- **Shuffle, repeat off/all/one**, next/previous with wrap-around at the queue edges.
- **Resume on launch**: the last track and position are restored *paused*, never auto-played.
- **Now Playing sheet**: draggable, artwork-derived backdrop, scrub-preview seeking (the platform seek fires once, on drag end).

### Playlists

- Create, rename, delete, add and remove tracks — all persisted with `HydratedBloc`.
- Track identity is the media-store id, so playlists survive rescans and re-sorting.
- Case-insensitive duplicate-name rejection.
- "Create playlist with this track" is a single event, so the track cannot be lost to a race.

### Interface

- Material 3 with a neon violet / pink / cyan color system.
- Dark, light and system themes; default is dark.
- Sort modes: title A–Z, title Z–A, artist A–Z.
- Sticky mini player above the navigation bar; tap to expand the full player.

---

## Architecture

Clean-architecture layering with a strict downward dependency rule:

```mermaid
flowchart TD
  subgraph Presentation
    UI[Pages & widgets]
    APB[AudioPlayerBloc]
    PLB[PlaylistBloc]
    SC[SettingsCubit]
  end

  subgraph Domain
    ENT[Entities<br/>Track · Playlist · AlbumInfo · ArtistInfo · FolderInfo]
    REPO[AudioRepository<br/><i>contract</i>]
  end

  subgraph Data
    IMPL[AudioRepositoryImpl]
    DS[LocalAudioDataSource]
  end

  SVC[AudioPlayerService<br/><i>just_audio + audio_session</i>]
  STORE[(Android MediaStore)]
  CACHE[(Artwork cache)]
  HYD[(Hydrated storage)]

  UI --> APB & PLB & SC
  APB --> REPO
  IMPL -. implements .-> REPO
  IMPL --> SVC
  IMPL --> DS
  DS --> STORE
  DS --> CACHE
  PLB --> HYD
  SC --> HYD
```

**Dependency injection** is a single `get_it` container (`lib/core/di/dependency_injection.dart`):

| Registration | Lifetime | Why |
| --- | --- | --- |
| `AudioPlayerService` | lazy singleton | One player, one audio session, one interruption subscription. |
| `LocalAudioDataSource` | lazy singleton | Reuses the platform query channel. |
| `AudioRepository` | lazy singleton | Stable facade over playback + scanning. |
| `SettingsCubit` | lazy singleton | One hydrated settings source of truth. |
| `AudioPlayerBloc` | factory | Fresh bloc per `BlocProvider`, sharing the singleton repository/settings. |
| `PlaylistBloc` | factory | Hydrated per provider, independent of playback. |

### State machine

`AudioPlayerBloc` emits explicit, mutually exclusive states:

| State | Meaning |
| --- | --- |
| `AudioPlayerInitial` | Constructed, nothing requested yet. |
| `AudioPlayerLoading` | Scan in flight. Existing UI data is preserved. |
| `AudioPlayerReady` | Library loaded, nothing playing. Carries tracks, albums, artists. |
| `AudioPlayerPlaying` | Active playback. Carries current track, shuffle, loop mode. |
| `AudioPlayerPaused` | Paused or restored session. Carries the same payload. |
| `AudioPlayerStopped` | Explicit stop. |
| `AudioPlayerError` | Scan or playback failure with a user-facing message. |

Playback state and library state are deliberately decoupled: `availableTracks`, `albums`, `artists` and `currentTrack` are also exposed as state-independent getters on the bloc. That is why a rescan can emit `Loading` without the mini player disappearing or the current track blanking out.

---

## Playback model

There are **two lists**, and keeping them separate is the core invariant:

1. **Library** — what the user browses. Filtered by the short-clip setting, sorted for display.
2. **Queue** — what the player is actually playing. Replaced only by an explicit play action.

```
tap track ──▶ PlayListEvent(queue: containing list, startWith: track)
                    │
                    ▼
          dedupe + filter by path
                    │
                    ▼
   ConcatenatingAudioSource(children: …)
                    │
                    ▼
   just_audio index ──▶ MediaItem tag ──▶ Track resolution
```

- `loadPlaylist` de-duplicates by lower-cased path and skips empty paths before handing sources to the player.
- Each `AudioSource` carries a `MediaItem` tag (id, title, artist, album, duration, art URI). The current track is resolved by matching that tag id back to the queue — the player index remains valid even when shuffle is enabled.
- Next/previous wrap to index `0` at the ends, so the controls never dead-end.
- Shuffle is applied to the player's order, not to the queue list, preserving index/tag mapping.
- `prepareTrack(track, position)` seeks without playing — used exclusively for the paused restore path.

### Startup sequence

```
WidgetsFlutterBinding.ensureInitialized()
  ├─ HydratedBloc.storage  → app documents directory
  ├─ JustAudioBackground.init  → notification channel, 512px art preload
  ├─ AudioSession.configure  → music profile, pause on takeover
  ├─ configureDependencies(audioSession)
  ├─ ArtworkCache.ensure()  → rebuild in-memory index from disk
  └─ runApp(AudioPlayerApp)
```

`main()` and `bootstrap()` accept injection seams (`boot`, `run`, `storage`, `initBackground`, `initSession`, `initDependencies`, `ensureArtwork`), which is what makes the boot path unit-testable.

---

## Data flow and persistence

```mermaid
sequenceDiagram
  participant UI as Widgets
  participant B as AudioPlayerBloc
  participant R as AudioRepository
  participant D as LocalAudioDataSource
  participant M as MediaStore

  UI->>B: InitializeAppEvent
  B->>B: emit Loading
  B->>R: scanLocalMusic() · scanAlbums() · scanArtists()
  R->>D: getAllTracks() · getAllAlbums() · getAllArtists()
  D->>M: querySongs / queryAlbums / queryArtists
  M-->>D: raw records
  D-->>R: sanitized Track / AlbumInfo / ArtistInfo
  R-->>B: collections
  B->>B: dedupe → short-clip filter → emit Ready
  B-->>UI: library + artwork cache warm-up
```

**Hydrated state**

| Store | Payload | Survives |
| --- | --- | --- |
| `SettingsCubit` | theme mode, sort, short-clip visibility, `lastTrackId`, `lastPositionMs` | App restart |
| `PlaylistBloc` | playlist id, name, ordered track ids, creation timestamp | App restart |

There is no database, no sync service and no migration layer. Hydrated JSON is the schema; `fromJson` is defensive and falls back to defaults on malformed data.

---

## Artwork pipeline

Artwork is the only app-owned media on disk, and it is treated like a cache, not a source of truth:

- Extracted as **400 px JPEG at quality 80** through `on_audio_query`.
- Written to `<application support>/artwork_cache/<mediaId>.jpg`.
- An in-memory `Set<int>` indexes what exists, so widgets never hit the filesystem on rebuild.
- `ArtworkCache.revision` is a `ValueNotifier<int>` bumped when new files land; artwork widgets listen and repaint in batches.
- Warming happens twice: synchronously indexed at boot (`ensure`) and asynchronously populated after every scan (`cacheArtwork`), yielding to the event loop every five files.
- The notification's `MediaItem.artUri` points at the cached file, preloaded at 512 px by `just_audio_background`.

---

## Tech stack

| Layer | Choice | Role |
| --- | --- | --- |
| UI | Flutter 3.41.6 · Material 3 | Rendering, theming, navigation |
| State | `flutter_bloc` 8 | Event/state orchestration |
| Persistence | `hydrated_bloc` 9 | JSON-backed settings and playlists |
| DI | `get_it` 7 | Composition root |
| Audio | `just_audio` 0.9 · `just_audio_background` · `audio_session` | Queue playback, notification, focus |
| Media | `on_audio_query` 2.9 | MediaStore queries and artwork |
| Platform | `permission_handler` · `path_provider` | Runtime permissions, cache directory |
| Value types | `equatable` | Structural equality for entities and states |
| Testing | `flutter_test` · `mocktail` 1.0 | Unit and widget tests |
| Tooling | `flutter_launcher_icons` · `image` | Adaptive icon generation |

---

## Project layout

```text
lib/
├── main.dart                    # Boot pipeline, theme, MultiBlocProvider
├── core/
│   ├── di/                      # get_it composition root
│   ├── errors/                  # AudioException hierarchy
│   └── utils/                   # ArtworkCache, DurationUtils, FileUtils
├── domain/
│   ├── entities/                # Track, AlbumInfo, ArtistInfo, FolderInfo, Playlist
│   └── repositories/            # AudioRepository contract
├── data/
│   ├── datasources/             # MediaStore access, permission gate, sanitization
│   └── repositories/            # AudioRepositoryImpl (playback + library facade)
├── services/
│   └── audio_player_service.dart # The only just_audio boundary
└── presentation/
    ├── bloc/                    # AudioPlayerBloc, PlaylistBloc, SettingsCubit
    ├── pages/                   # Home, Albums, Artists, Folders, Playlists, Settings, …
    └── widgets/                 # TrackTile, MiniPlayer, NowPlayingSheet, PlayerControls, …
test/                            # 32 suites: unit, bloc, data, widget
tool/                            # Coverage, line-audit, WAV and icon generators
```

Dependency direction: `presentation → domain ← data`, with `services` reached only through the domain contract.

---

## Getting started

- Flutter **3.41.6**, pinned in [`.fvmrc`](.fvmrc).
- Android SDK, JDK 17, and an Android device or emulator (API 24+).
- Use a device with a few local audio files to try library scanning.

With FVM installed:

```sh
fvm install
fvm flutter pub get
fvm flutter run
```

If you already have Flutter 3.41.6 on your PATH, run the same `flutter` commands without the `fvm` prefix. The Android build is for development; see [release notes](#build-and-release) before sharing an APK.

---

## Testing and quality gates

The repository contains 32 Dart test suites, including unit and widget tests for startup, data and repository logic, playback state, settings, playlists, and UI. A fresh run on Flutter 3.41.6 passed **271 tests** and measured **98.93% Dart line coverage** (1,847 of 1,867 lines across 31 files). The checked-in [LCOV snapshot](coverage/lcov.info) records a previous run with a different line count. Neither report measures branch coverage, native Android code, or playback on a real device. Static analysis reported seven import diagnostics (two warnings and five infos); the project does not yet have CI.

Run the checks from the repository root:

```sh
fvm flutter pub get
fvm flutter analyze
fvm flutter test --coverage
fvm dart run tool/coverage_report.dart --min 75
fvm dart run tool/uncovered_lines.dart
```

The coverage command above checks a **75% aggregate line-coverage floor** for the files in the report. It does not enforce 75% for every file. Before a release, also check permission denial, library refresh during playback, headset and lock-screen controls, and resumed playback on an Android device.

---

## Build and release

```powershell
flutter build apk --release
```

Production notes:

- `applicationId` is still the template placeholder `com.example.audio_player_simple`.
- Release builds are currently signed with the **debug key** (`android/app/build.gradle.kts`). Add a real keystore and `key.properties` before distribution — and never commit either.
- R8 minification and resource shrinking are enabled for release. A starter keep-rules file exists at `android/app/proguard-rules.pro`, but it is not yet wired into the release build (no `proguardFiles` entry in `android/app/build.gradle.kts`).
- `minSdk 24`, `targetSdk 36`, Java/Kotlin target 17.

---

## Tooling

| Script | Purpose |
| --- | --- |
| `tool/coverage_report.dart` | Per-file LCOV table, total percentage, non-zero exit below `--min`. |
| `tool/uncovered_lines.dart` | Lists the exact uncovered line numbers per `lib/` file. |
| `tool/gen_wav.dart` | Generates sine-wave WAV fixtures for manual playback testing. |
| `tool/make_icon_assets.dart` | Builds legacy + adaptive launcher icon source PNGs. |

---

## Privacy by construction

The app plays on-device audio and does not require an account or use an app-operated audio upload service. Settings and playlists are stored as app data, and artwork is cached locally.

- The main Android manifest does not declare `INTERNET`. Flutter debug and profile manifests do for development tooling. Inspect the merged release manifest before making any claim about packaged permissions.
- The app requests media access to read the local library. The current code can fall back to Android's **All files access**; that's broader than an audio player should need. Replace that fallback with scoped audio permissions and test denied and granted states before production distribution.
- App metadata can be subject to Android backup settings. Local playback does not imply that every piece of app data is excluded from system backups.

---

## Platform

- **Android is the supported target**: API 24 minimum, API 36 target, foreground media service and MediaStore integration.
- The repository also carries Flutter's `web/` and `windows/` scaffolding, but the audio/media plugins are mobile-oriented and those targets are not part of the supported surface.

---

## Project status

A personal-use application, not a published product:

- Release signing and the application id are still placeholders.
- The in-app About screen shows `2.1.0` while `pubspec.yaml` declares `1.0.0+1`; keep them in sync when versioning.
- No CI pipeline is checked in. Analysis, tests, and the coverage report are run locally.
- No license is declared.

---

