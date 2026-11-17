# AGENTS.md

Offline music player for Android: scans the device media store, browses it by
track, folder, album and artist, and plays it with a mini player, a full-screen
player and user playlists.

## Setup commands

The Flutter SDK is FVM-managed. The `flutter` on PATH is 3.24.5 and cannot
resolve this project. Put the pinned SDK first (PowerShell):

    $env:PATH = "C:\Users\omarmahmoud\fvm\versions\3.41.6\bin;$env:PATH"

- Install deps: `flutter pub get`
- Start dev:    `flutter run`
- Build:        `flutter build apk --release`
- Test:         `flutter test`
- Analyze:      `flutter analyze`

Adding a `.fvmrc` with `{"flutter": "3.41.6"}` makes `fvm flutter <cmd>` work
too, and is the cleaner fix.

## Project layout

- `lib/core/` — dependency injection (`get_it`), utils, custom exceptions
- `lib/domain/` — entities (`Track`, `Playlist`) and the repository interface
- `lib/data/` — the media store data source and the repository implementation
- `lib/services/` — `AudioPlayerService`, the only thing that talks to `just_audio`
- `lib/presentation/bloc/` — `AudioPlayerBloc`, `PlaylistBloc`, `SettingsCubit`
- `lib/presentation/pages/` — one file per screen
- `lib/presentation/widgets/` — shared widgets (`TrackTile`, `TrackArtwork`, mini player)
- `test/` — unit and widget tests
- `tool/` — one-off scripts, not part of the app

Layers only depend downwards: `presentation` → `domain` ← `data`, and
`services` is reached through `domain/repositories/audio_repository.dart`.

## Code style

- Dart 3, `flutter_lints` 5 rules, 2-space indent, trailing commas
- `const` constructors wherever the values are known at compile time
- `debugPrint` instead of `print`
- One formatter per job: `FileUtils`, `DurationUtils` — never copy a formatter
  into a widget
- Naming: `_thing` for a private member, `Thing` for a class, no `I` prefixes

## Testing instructions

- Unit tests: `flutter test`
- Widget tests live next to the unit tests under `test/`
- Mock every dependency with `mocktail` (`class MockX extends Mock implements X {}`)
- `HydratedBloc` tests need a mock `HydratedStorage` installed in `setUp`
- Add a test for every new behaviour, especially for a bug fix
- Coverage: `flutter test --coverage`, then
  `dart run tool/coverage_report.dart --min 75` (the report script lands with
  the phase 3 test work; the floor is 75% of the lines in `lib/`)

## Security

- Never commit a keystore, `key.properties`, or any credential
- No analytics, no network calls — nothing about the user's music leaves the
  device
- Ask for `READ_MEDIA_AUDIO` only; `MANAGE_EXTERNAL_STORAGE` needs a reason
- Keep the storage permission request behind a short rationale screen

## Notes

- This project is **not under version control yet**. There is no branch, commit
  or PR convention to follow.
- The app is personal-use only: the Android `applicationId` is still
  `com.example.audio_player_simple` and release builds are signed with the
  debug key.
