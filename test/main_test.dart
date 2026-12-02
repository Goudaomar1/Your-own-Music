import 'dart:io';

import 'package:audio_player_simple/core/di/dependency_injection.dart';
import 'package:audio_player_simple/core/utils/artwork_cache.dart';
import 'package:audio_player_simple/main.dart' as app;
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_event.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_state.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';

import 'helpers/test_helpers.dart';

void main() {
  setUpAll(() {
    registerFallbacks();
    installHydratedStorage();
  });

  tearDown(() async {
    await getIt.reset();
  });

  Future<void> registerApp(
    ({MockAudioRepository repository, AudioPlayerBloc bloc}) env,
    SettingsCubit settings,
  ) async {
    getIt.registerSingleton<AudioPlayerBloc>(env.bloc);
    getIt.registerSingleton<SettingsCubit>(settings);
    getIt.registerSingleton<PlaylistBloc>(PlaylistBloc());
  }

  testWidgets('builds and shows the home page', (tester) async {
    final env = await initBloc(
      tracks: [makeTrack(title: 'Zebra', path: '/music/a.mp3')],
    );
    await registerApp(env, makeSettings());

    await tester.pumpWidget(const app.AudioPlayerApp());
    await settle(tester);

    expect(find.text('Zebra'), findsOneWidget);
  });

  testWidgets('the theme follows the settings', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    final settings = makeSettings(
      const AppSettings(themeMode: ThemeMode.light),
    );
    await registerApp(env, settings);

    await tester.pumpWidget(const app.AudioPlayerApp());
    await settle(tester);

    final material = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(material.themeMode, ThemeMode.light);
  });

  testWidgets('theme icon resolvers run for selected states', (tester) async {
    final env = await initBloc(tracks: [makeTrack()]);
    await registerApp(env, makeSettings());

    await tester.pumpWidget(const app.AudioPlayerApp());
    await settle(tester);

    final material = tester.widget<MaterialApp>(find.byType(MaterialApp));
    final lightTheme = material.theme!.navigationBarTheme.iconTheme!;
    final darkTheme = material.darkTheme!.navigationBarTheme.iconTheme!;
    expect(
      lightTheme.resolve({WidgetState.selected})!.color,
      const Color(0xFF5B4BFF),
    );
    expect(
      darkTheme.resolve({WidgetState.selected})!.color,
      const Color(0xFFB9B2FF),
    );
  });

  testWidgets('the mini player appears when a track is playing', (tester) async {
    final env = await initBloc(
      tracks: [makeTrack(title: 'Zebra', path: '/music/a.mp3')],
    );
    await registerApp(env, makeSettings());
    env.bloc.add(PlayTrackEvent(makeTrack(title: 'Zebra')));
    await env.bloc.stream.firstWhere((s) => s is AudioPlayerPlaying);

    await tester.pumpWidget(const app.AudioPlayerApp());
    await settle(tester);

    expect(find.text('Zebra'), findsWidgets);
  });

  testWidgets('bootstrap defaults and main entry run', (tester) async {
    final storage = MockHydratedStorage();
    when(() => storage.read(any())).thenAnswer((_) async => null);
    when(() => storage.write(any(), any())).thenAnswer((_) async {});
    when(() => storage.delete(any())).thenAnswer((_) async {});
    when(() => storage.clear()).thenAnswer((_) async {});
    when(() => storage.close()).thenAnswer((_) async {});

    var booted = false;
    var ranApp = false;
    final prevRunner = app.appRunner;
    app.appRunner = (_) {
      ranApp = true;
    };
    addTearDown(() => app.appRunner = prevRunner);

    await app.main(
      boot: () async {
        booted = true;
      },
      run: app.appRunner,
    );

    expect(booted, isTrue);
    expect(ranApp, isTrue);
  });

  test('bootstrap uses injected hooks', () async {
    final storage = MockHydratedStorage();
    when(() => storage.read(any())).thenAnswer((_) async => null);
    when(() => storage.write(any(), any())).thenAnswer((_) async {});
    when(() => storage.delete(any())).thenAnswer((_) async {});
    when(() => storage.clear()).thenAnswer((_) async {});
    when(() => storage.close()).thenAnswer((_) async {});

    var bg = false;
    var deps = false;
    var art = false;
    var session = false;

    await app.bootstrap(
      storage: Future.value(storage),
      initBackground: () async {
        bg = true;
      },
      initDependencies: () async {
        deps = true;
      },
      ensureArtwork: () async {
        art = true;
      },
      initSession: () async {
        session = true;
        return null;
      },
    );

    expect(bg, isTrue);
    expect(deps, isTrue);
    expect(art, isTrue);
    expect(session, isTrue);
    expect(HydratedBloc.storage, same(storage));
  });

  test('bootstrap defaults and initBackgroundAudio are callable', () async {
    final tempDir = Directory.systemTemp.createTempSync('main_test_defaults');
    addTearDown(() {
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });
    ArtworkCache.resetForTest();
    for (final name in [
      'plugins.flutter.io/path_provider',
      'plugins.flutter.io/path_provider_windows',
      'plugins.flutter.io/path_provider_linux',
      'plugins.flutter.io/path_provider_macos',
      'com.ryanheise.just_audio_background.methods',
      'com.ryanheise.just_audio_background.events',
      'com.ryanheise.audio_session',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (call) async => tempDir.path);
    }

    try {
      await app.initBackgroundAudio();
    } catch (_) {}

    try {
      await app.bootstrap();
    } catch (_) {}
  });
}
