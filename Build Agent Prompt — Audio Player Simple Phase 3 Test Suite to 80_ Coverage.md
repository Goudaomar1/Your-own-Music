# Build Agent Prompt — Audio Player Simple: Phase 3 Test Suite to 80% Coverage

*Paste everything below this line directly to the build agent.*

---

## Your task

You are a build agent working on a Flutter project. Build a complete test suite that raises line coverage of `lib/` to **80% or greater**. You do not design the testing strategy from scratch — build exactly the file structure and test counts specified below, respecting every architecture rule and restriction. Where an exact test name or assertion isn't spelled out, design a test that is specific and meaningful for the corresponding production code — do not pad files with trivial tests just to hit a number.

## Project location & environment

- Repo root: `C:\Users\omarmahmoud\Audio_player_simple`
- Flutter SDK: **3.41.6**, at `C:\Users\omarmahmoud\fvm\versions\3.41.6` (via FVM). **Never use the `flutter` on PATH** — that is a broken 3.24.5 install.
- No git repository exists for this project. Do not run any git commands.
- `AGENTS.md` exists at the repo root — read it for conventions before starting.
- Do not touch anything under `md_drafts/`. `PLAYLIST_GUIDE.md` and `TESTING_CHECKLIST.md` remain at the repo root; read-only context, not to be modified.

## Current status (already verified — do not redo this work)

- `flutter analyze` → *No issues found!*
- `flutter test` → 7/7 passing (1 existing file, 90 lines, pure entity logic).
- Current `lib/` coverage: roughly 2–4%.
- 31 Dart files in `lib/`, \~4,300 lines total.
- Phase 1 (11 must-fix items) and phase 2 are complete and verified. This brief covers phase 3 only.

## Hard restrictions — do not violate

1. No new dependency in `pubspec.yaml`. The coverage report is a custom script that parses `coverage/lcov.info` directly (spec below) — nothing added to `pubspec.yaml`.
2. Exactly two production-code seams are allowed, no others (see below). Every other line in `lib/` is tested as-is, with no behavior changes.
3. Never initialize or use the `get_it` service-locator container in a test. It is a global singleton with no reset between tests. Construct blocs/cubits/services directly, injecting mocks through constructor parameters.
4. If a test exposes a genuine bug in `lib/`, do **not** fix it by changing production code. Leave the test in place (documenting the failure) and report the bug separately in your final report.

## Allowed production seams (the only two changes to `lib/`)

**Seam 1 — already done, verify only, do not modify:**

```dart
// lib/services/audio_player_service.dart
AudioPlayerService({AudioPlayer? player}) : _player = player ?? AudioPlayer();
```

**Seam 2 — you add this one:**

```dart
// lib/data/datasources/local_audio_datasource.dart
class LocalAudioDataSourceImpl implements LocalAudioDataSource {
  final OnAudioQuery _audioQuery;
  LocalAudioDataSourceImpl({OnAudioQuery? query})
      : _audioQuery = query ?? OnAudioQuery();
  // ...rest of class unchanged
}
```

## Architecture the tests must respect

Three pieces of state, one rule: **identify by identity, never by position.**

```
_library : List<Track>   everything the user browses; the only list the short-clip filter changes
_queue   : List<Track>   what just_audio actually plays; set by PlayListEvent
_current : Track?        the playing song, resolved from the media item id
```

- `AudioPlayerBloc` owns `_library`, `_queue`, `_current`. It must do no index arithmetic to find "the current track" — a test should fail if index-based logic creeps in, not validate it.
- `AudioPlayerService` owns the player, a queue mirror, `currentTrack`, and the play position.
- `AudioPlayerService.currentTrack` resolution path: `sequence[player.currentIndex].tag` → `MediaItem.id` → look up the track in the service's queue. **`player.currentIndex` is always in original sequence order, even with shuffle on — never remapped through `shuffleIndices`.** Include a test that plays with shuffle on and asserts `currentTrack` still resolves correctly.
- `TrackTile.queue` scopes playback: tapping a track inside a folder, album, artist, or playlist queues that containing list, not the whole library.
- The short-clip filter changes `_library` only — queue and playback must be unaffected.
- `AudioPlayerBloc` emits its new state **before** awaiting any platform call (e.g. play/pause), so the UI icon never lags the tap. Test this ordering explicitly.

## Known risks — handle each explicitly

- **Artwork grids** (`QueryArtworkWidget` on the album/artist grid pages) depend on the native plugin channel `com.lucasjosino.on_audio_query`. Either mock that channel in those two widget tests, or deliberately exclude those pages and source the missing coverage elsewhere — state which you did in the final report.
- **`ArtworkCache` holds static state.** Its test file must install a `path_provider` platform-channel mock and call `ArtworkCache.ensure()` exactly once, early, in file order — not per test — or state leaks across tests.
- **`HydratedBloc.storage` must be set** (e.g. to in-memory/mock storage) before constructing any cubit/bloc that extends `HydratedCubit`/`HydratedBloc`, or construction throws.
- **`just_audio` 0.9.46 has no platform-level test injection.** Use a `mocktail` fake of `AudioPlayer` injected through Seam 1 for the service test.

## Required file structure and test counts

Build exactly these files. Counts are a floor for that file's responsibility, not a padding target.

| File | Tests | Notes |
| --- | --- | --- |
| `test/helpers/test_helpers.dart` | — | Shared mocks/builders only; not a test file; not counted in coverage |
| `test/domain/track_test.dart` | 9 | Pure entity logic |
| `test/domain/playlist_test.dart` | 5 | Pure entity logic |
| `test/core/file_utils_test.dart` | 4 |  |
| `test/core/duration_utils_test.dart` | 3 |  |
| `test/core/artwork_cache_test.dart` | 5 | See `ArtworkCache` risk above |
| `test/data/local_audio_datasource_test.dart` | 12 | Exercises Seam 2 |
| `test/data/audio_repository_impl_test.dart` | 12 |  |
| `test/services/audio_player_service_test.dart` | 12 | Exercises Seam 1; include the shuffle/`currentIndex` test above |
| `test/presentation/audio_player_bloc_test.dart` | 26 | Include: identity-not-position tests for library/queue/current; filter isolation from queue/playback; state-before-platform-call ordering; `TrackTile.queue` scoping |
| `test/presentation/playlist_bloc_test.dart` | 13 |  |
| `test/presentation/settings_cubit_test.dart` | 10 | Respect `HydratedBloc.storage` setup risk above |
| `test/presentation/pages/*.dart` | 22 across 7 files | Mock the `on_audio_query` channel for album/artist grid pages |
| `test/presentation/widgets/*.dart` | 28 across 7 files |  |
| `test/main_test.dart` | 3 |  |

**Note:** the planning session that produced these counts also specified individual test names and assertions for every row; that detailed list is not included in this brief. Write each test to cover a real branch, edge case, or error path of the corresponding production file rather than a shallow line-hit.

## Coverage report script

Create `tool/coverage_report.dart`. Requirements:

- Parse `coverage/lcov.info` directly — no new package dependency.
- Print one line of coverage per file, plus a total line, across all of `lib/`.
- Accept `--min <percent>` and exit non-zero if total line coverage is below it.

## Definition of done — verify all five

1. `flutter analyze` → *No issues found!*
2. `flutter test` → all tests pass; no skipped or pending tests.
3. `flutter test --coverage` then `dart run tool/coverage_report.dart --min 80` → exits 0, total line coverage of `lib/` ≥ 80%.
4. `pubspec.yaml` unchanged.
5. Final report containing: the per-file coverage table, the total percentage, and any production bug the tests exposed (failing test + description — do not fix it in `lib/`).

## Do not

- Add anything to `pubspec.yaml`.
- Touch `md_drafts/`.
- Initialize a git repository or run git commands.
- Use the `get_it` container in any test.
- Change `lib/` behavior beyond the two listed seams.
- Use the `flutter` binary on PATH.
- "Fix" a production bug a test reveals — report it instead.
