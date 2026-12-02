import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import 'core/di/dependency_injection.dart';
import 'core/utils/artwork_cache.dart';
import 'presentation/bloc/audio_player_bloc.dart';
import 'presentation/bloc/playlist_bloc.dart';
import 'presentation/bloc/settings_cubit.dart';
import 'presentation/pages/home_page.dart';

const _neonViolet = Color(0xFF5B4BFF);
const _neonPink = Color(0xFFE91EC4);
const _neonCyan = Color(0xFF00B8D4);

@visibleForTesting
void Function(Widget) appRunner = runApp;

@visibleForTesting
Future<void> initBackgroundAudio() => JustAudioBackground.init(
      androidNotificationChannelId: 'com.example.audio_player_simple.audio',
      androidNotificationChannelName: 'Audio playback',
      androidNotificationOngoing: true,
      preloadArtwork: true,
      artDownscaleWidth: 512,
      artDownscaleHeight: 512,
    );

/// Prepares the shared audio session so a phone call pauses playback instead
/// of just lowering the volume.
@visibleForTesting
Future<AudioSession?> initAudioSession() async {
  try {
    final session = await AudioSession.instance;
    await session.configure(
      const AudioSessionConfiguration.music()
          .copyWith(androidWillPauseWhenDucked: false),
    );
    return session;
  } catch (e) {
    debugPrint('[AudioPlayerApp] Audio session setup failed: $e');
    return null;
  }
}

Future<void> main({
  Future<void> Function()? boot,
  void Function(Widget)? run,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await (boot ?? bootstrap)();
  (run ?? appRunner)(const AudioPlayerApp());
}

@visibleForTesting
Future<void> bootstrap({
  Future<HydratedStorage>? storage,
  Future<void> Function()? initBackground,
  Future<void> Function()? initDependencies,
  Future<void> Function()? ensureArtwork,
  Future<AudioSession?> Function()? initSession,
}) async {
  HydratedBloc.storage =
      await (storage ?? HydratedStorage.build(
        storageDirectory: await getApplicationDocumentsDirectory(),
      ));
  await (initBackground ?? initBackgroundAudio)();
  final audioSession = await (initSession ?? initAudioSession)();
  if (initDependencies != null) {
    await initDependencies();
  } else {
    await configureDependencies(audioSession: audioSession);
  }
  await (ensureArtwork ?? ArtworkCache.ensure)();
}

class AudioPlayerApp extends StatelessWidget {
  const AudioPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>(
          create: (context) => getIt<AudioPlayerBloc>(),
          lazy: false,
        ),
        BlocProvider<PlaylistBloc>(
          create: (context) => getIt<PlaylistBloc>(),
          lazy: false,
        ),
        BlocProvider<SettingsCubit>(
          create: (context) => getIt<SettingsCubit>(),
          lazy: false,
        ),
      ],
      child: BlocBuilder<SettingsCubit, AppSettings>(
        builder: (context, settings) {
          return MaterialApp(
            title: 'Audio Player',
            theme: _buildNeonLightTheme(),
            darkTheme: _buildNeonDarkTheme(),
            themeMode: settings.themeMode,
            home: const HomePage(),
            debugShowCheckedModeBanner: false,
          );
        },
      ),
    );
  }

  ThemeData _buildNeonLightTheme() {
    const scheme = ColorScheme.light(
      primary: _neonViolet,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE6E2FF),
      onPrimaryContainer: Color(0xFF170F66),
      secondary: _neonPink,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFFD7F2),
      onSecondaryContainer: Color(0xFF3B0034),
      tertiary: _neonCyan,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFCBF6FF),
      onTertiaryContainer: Color(0xFF003442),
      error: Color(0xFFB3261E),
      onError: Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF7F7FE),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF7F7FE),
        foregroundColor: Color(0xFF170F66),
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: scheme.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: _neonViolet);
          }
          return const IconThemeData(color: Color(0xFF5A5B72));
        }),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: _neonViolet,
        thumbColor: _neonViolet,
        inactiveTrackColor: Color(0xFFE0E0EE),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: _neonViolet),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: _neonViolet,
        foregroundColor: Colors.white,
      ),
    );
  }

  ThemeData _buildNeonDarkTheme() {
    const scheme = ColorScheme.dark(
      primary: Color(0xFFB9B2FF),
      onPrimary: Color(0xFF241A78),
      primaryContainer: Color(0xFF3F33B8),
      onPrimaryContainer: Color(0xFFE6E2FF),
      secondary: Color(0xFFFFA8E6),
      onSecondary: Color(0xFF5C0050),
      secondaryContainer: Color(0xFF9C1F82),
      onSecondaryContainer: Color(0xFFFFD7F2),
      tertiary: Color(0xFF5EDBEE),
      onTertiary: Color(0xFF003642),
      tertiaryContainer: Color(0xFF00687D),
      onTertiaryContainer: Color(0xFFCBF6FF),
      surface: Color(0xFF12131C),
      onSurface: Color(0xFFE4E1F0),
      surfaceContainerHigh: Color(0xFF1C1D2A),
      surfaceContainerHighest: Color(0xFF272837),
      onSurfaceVariant: Color(0xFFC6C4D8),
      outlineVariant: Color(0xFF3A3B4E),
      error: Color(0xFFF2B8B5),
      onError: Color(0xFF601410),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF0E0F18),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0E0F18),
        foregroundColor: Color(0xFFE4E1F0),
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF14151F),
        indicatorColor: scheme.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: Color(0xFFB9B2FF));
          }
          return const IconThemeData(color: Color(0xFFC6C4D8));
        }),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: Color(0xFFB9B2FF),
        thumbColor: Color(0xFFB9B2FF),
        inactiveTrackColor: Color(0xFF2C2D3D),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB9B2FF)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Color(0xFFB9B2FF),
        foregroundColor: Color(0xFF241A78),
      ),
    );
  }
}
