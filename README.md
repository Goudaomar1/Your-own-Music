<p align="center">
  <img src="assets/icon/app_icon.png" width="96" height="96" alt="Your Own Music app icon">
</p>

<h1 align="center">Your Own Music</h1>

<p align="center">Organize and play your music offline on Android.</p>

<p align="center">
  <strong>v1.0.1</strong> · Android 7.0+ · Flutter
</p>

<p align="center">
  <a href="https://github.com/Goudaomar1/Your-own-Music/releases/download/v1.0.1/Your-Own-Music-v1.0.1-android.apk"><strong>Download APK</strong></a>
  · <a href="https://github.com/Goudaomar1/Your-own-Music/releases/tag/v1.0.1">Release notes</a>
  · <a href="#building-from-source">Build from source</a>
  · <a href="#privacy">Privacy</a>
</p>

Explore your music by album, artist, or folder, build playlists, and control playback from the lock screen. When you add new tracks, refresh the library without interrupting the song or changing what plays next.

<p align="center">
  <img src="docs/screenshots/tracks.jpg" width="23%" alt="Track library with the mini player active">
  <img src="docs/screenshots/now-playing.jpg" width="23%" alt="Now Playing with cover art, a seek bar, and playback controls">
  <img src="docs/screenshots/albums.jpg" width="23%" alt="Album browser with a two-column artwork grid">
  <img src="docs/screenshots/playlist.jpg" width="23%" alt="Playlist with five tracks and a Play all button">
</p>

<p align="center"><strong>Tracks &amp; mini player · Now Playing · Albums · Playlists</strong></p>

## What you can do

- **Browse your collection.** Browse albums and artists with artwork, or use folders to find files where you saved them. Short clips and ringtones are hidden by default and can be shown in Settings.
- **Keep listening in the background.** Control playback from the mini player, the full Now Playing screen, Android media controls, or a headset. Shuffle, repeat, and seek within the track.
- **Make playlists.** Create, rename, and edit local playlists. When you reopen the app, the last track and saved position come back paused.
- **Make it yours.** Choose dark, light, or system theme and sort tracks by title or artist.

## Android 1.0.1

This build adds an explanation before Android asks for audio access and a way to recover from permission denial. It requests audio access on Android 13 and later, and legacy read access through Android 12. The build number is **2**, and Settings shows the version installed on the device.

Install the [signed Android APK](https://github.com/Goudaomar1/Your-own-Music/releases/download/v1.0.1/Your-Own-Music-v1.0.1-android.apk) on Android 7.0 or later. You can verify the download against [SHA256SUMS.txt](https://github.com/Goudaomar1/Your-own-Music/releases/download/v1.0.1/SHA256SUMS.txt).

The new package ID, `io.github.goudaomar1.yourownmusic`, installs alongside older development builds. The two installs keep separate settings and playlists.

## Building from source

Use **Flutter 3.41.6**, Android SDK 36, and JDK 17. The Flutter version is pinned in [.fvmrc](.fvmrc). With FVM installed:

```sh
fvm install
fvm flutter pub get
fvm flutter run
```

With Flutter 3.41.6 already on your PATH, run the same Flutter commands without `fvm`. For a development APK use `flutter build apk --debug`.

A release build requires a signing key. Create an ignored `android/key.properties` file with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`. The keystore path can be absolute or relative to `android/`. Keep the key and credentials outside Git and back them up securely. Run `flutter build apk --release` to build the signed APK.

## How it works

- **Library and playback have separate lifecycles.** Android MediaStore provides browsable tracks. [AudioPlayerService](lib/services/audio_player_service.dart) owns the active `just_audio` queue, so a library refresh can pick up new files without replacing what is playing.
- **Playback extends beyond the Flutter screen.** Android’s media session exposes the current track and transport controls to the lock screen and headset. The app saves the last track and position so it can restore them paused on launch.
- **Permission changes are part of the UI flow.** The app handles denial, return from Android Settings, and revocation. The [repository interface](lib/domain/repositories/audio_repository.dart) keeps platform access behind a boundary that the BLoC and widget tests can exercise.

### Checks

```sh
fvm flutter analyze
fvm flutter test --coverage
fvm dart run tool/coverage_report.dart --min 75
```

Version 1.0.1 passed **280 tests**, reached **98.53% Dart line coverage**, and passed static analysis. The signed APK was tested on an Android 15 emulator through a clean install, permission denial and recovery, playback, and permission revocation. The [release checklist](docs/android-release-and-ios-plan.md) covers physical-device testing.

## Privacy

Your Own Music plays local files and requires no account. Settings, playlists, and artwork stay in app storage. The Android release APK declares no Internet permission. Android system backup settings can apply to app data.

