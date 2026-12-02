import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_helpers.dart';

void main() {
  late SettingsCubit cubit;

  setUpAll(() {
    registerFallbacks();
    installHydratedStorage();
  });

  setUp(() {
    cubit = SettingsCubit();
  });

  tearDown(() async {
    await cubit.close();
  });

  group('changing the settings', () {
    test('sets the theme mode', () {
      cubit.setThemeMode(ThemeMode.light);
      expect(cubit.state.themeMode, ThemeMode.light);

      cubit.setThemeMode(ThemeMode.system);
      expect(cubit.state.themeMode, ThemeMode.system);
    });

    test('sets the sort order', () {
      cubit.setSort(TrackSort.artistAsc);
      expect(cubit.state.sort, TrackSort.artistAsc);
    });

    test('turns the short-track filter on and off', () {
      expect(cubit.state.showShortTracks, isFalse);

      cubit.setShowShortTracks(true);
      expect(cubit.state.showShortTracks, isTrue);

      cubit.setShowShortTracks(false);
      expect(cubit.state.showShortTracks, isFalse);
    });

    test('saves the playback state', () {
      cubit.savePlaybackState('42', 1500);

      expect(cubit.state.lastTrackId, '42');
      expect(cubit.state.lastPositionMs, 1500);
    });

    test('clears the playback position and track', () {
      cubit.savePlaybackState('42', 1500);

      cubit.clearPlaybackState();

      expect(cubit.state.lastPositionMs, 0);
      expect(cubit.state.lastTrackId, isNull);
    });
  });

  group('persistence', () {
    test('toJson writes every field', () {
      cubit.setThemeMode(ThemeMode.light);
      cubit.setSort(TrackSort.titleDesc);
      cubit.setShowShortTracks(true);
      cubit.savePlaybackState('42', 1500);

      final json = cubit.toJson(cubit.state)!;

      expect(json['themeMode'], ThemeMode.light.index);
      expect(json['sort'], TrackSort.titleDesc.index);
      expect(json['showShortTracks'], isTrue);
      expect(json['lastTrackId'], '42');
      expect(json['lastPositionMs'], 1500);
    });

    test('fromJson reads every field back', () {
      final settings = cubit.fromJson({
        'sort': TrackSort.artistAsc.index,
        'themeMode': ThemeMode.light.index,
        'showShortTracks': true,
        'lastTrackId': '42',
        'lastPositionMs': 1500,
      })!;

      expect(settings.sort, TrackSort.artistAsc);
      expect(settings.themeMode, ThemeMode.light);
      expect(settings.showShortTracks, isTrue);
      expect(settings.lastTrackId, '42');
      expect(settings.lastPositionMs, 1500);
    });

    test('fromJson falls back for an out-of-range index', () {
      final settings = cubit.fromJson({
        'sort': 99,
        'themeMode': -3,
      })!;

      expect(settings.sort, TrackSort.titleAsc);
      expect(settings.themeMode, ThemeMode.dark);
    });

    test('fromJson falls back for a corrupt map', () {
      final settings = cubit.fromJson({'sort': 'not a number'})!;

      expect(settings.sort, TrackSort.titleAsc);
      expect(settings.themeMode, ThemeMode.dark);
      expect(settings.showShortTracks, isFalse);
      expect(settings.lastPositionMs, 0);
    });
  });

  group('AppSettings', () {
    test('copyWith replaces only the given fields', () {
      const settings = AppSettings(
        sort: TrackSort.titleAsc,
        themeMode: ThemeMode.dark,
        showShortTracks: false,
        lastTrackId: '1',
        lastPositionMs: 10,
      );

      final renamed = settings.copyWith(themeMode: ThemeMode.light);

      expect(renamed.themeMode, ThemeMode.light);
      expect(renamed.sort, settings.sort);
      expect(renamed.lastTrackId, '1');
      expect(renamed.lastPositionMs, 10);
    });

    test('props compare by value', () {
      const a = AppSettings(lastTrackId: '1');
      const b = AppSettings(lastTrackId: '1');
      const c = AppSettings(lastTrackId: '2');

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });
}
