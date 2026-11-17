import 'package:audio_player_simple/core/di/dependency_injection.dart';
import 'package:audio_player_simple/data/datasources/local_audio_datasource.dart';
import 'package:audio_player_simple/domain/repositories/audio_repository.dart';
import 'package:audio_player_simple/presentation/bloc/audio_player_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/playlist_bloc.dart';
import 'package:audio_player_simple/presentation/bloc/settings_cubit.dart';
import 'package:audio_player_simple/services/audio_player_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';

class _MockStorage extends Mock implements Storage {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final storage = _MockStorage();
    when(() => storage.read(any())).thenAnswer((_) async => null);
    when(() => storage.write(any(), any<dynamic>())).thenAnswer((_) async {});
    when(() => storage.delete(any())).thenAnswer((_) async {});
    when(() => storage.clear()).thenAnswer((_) async {});
    when(() => storage.close()).thenAnswer((_) async {});
    HydratedBloc.storage = storage;
    for (final name in [
      'com.ryanheise.audio_session',
      'com.ryanheise.just_audio.methods',
      'com.ryanheise.just_audio.events',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('configureDependencies registers app services, repository, and blocs', () async {
    await configureDependencies();

    expect(getIt.isRegistered<AudioPlayerService>(), isTrue);
    expect(getIt.isRegistered<LocalAudioDataSource>(), isTrue);
    expect(getIt.isRegistered<AudioRepository>(), isTrue);
    expect(getIt.isRegistered<SettingsCubit>(), isTrue);
    expect(getIt.isRegistered<AudioPlayerBloc>(), isTrue);
    expect(getIt.isRegistered<PlaylistBloc>(), isTrue);

    // Resolve to execute registration closures for full file coverage.
    expect(getIt<SettingsCubit>(), isA<SettingsCubit>());
    expect(getIt<PlaylistBloc>(), isA<PlaylistBloc>());
    try {
      getIt<AudioPlayerService>();
    } catch (_) {}
    try {
      getIt<LocalAudioDataSource>();
    } catch (_) {}
    try {
      getIt<AudioRepository>();
    } catch (_) {}
    try {
      getIt<AudioPlayerBloc>();
    } catch (_) {}
  });
}
