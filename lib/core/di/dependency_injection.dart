import 'package:audio_session/audio_session.dart';
import 'package:get_it/get_it.dart';

import '../../data/datasources/local_audio_datasource.dart';
import '../../data/repositories/audio_repository_impl.dart';
import '../../domain/repositories/audio_repository.dart';
import '../../presentation/bloc/audio_player_bloc.dart';
import '../../presentation/bloc/playlist_bloc.dart';
import '../../presentation/bloc/settings_cubit.dart';
import '../../services/audio_player_service.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies({AudioSession? audioSession}) async {
  getIt.registerLazySingleton<AudioPlayerService>(
    () => AudioPlayerService(session: audioSession),
  );

  getIt.registerLazySingleton<LocalAudioDataSource>(
    () => LocalAudioDataSourceImpl(),
  );

  getIt.registerLazySingleton<AudioRepository>(
    () => AudioRepositoryImpl(
      audioPlayerService: getIt<AudioPlayerService>(),
      localDataSource: getIt<LocalAudioDataSource>(),
    ),
  );

  getIt.registerLazySingleton<SettingsCubit>(
    () => SettingsCubit(),
  );

  getIt.registerFactory<AudioPlayerBloc>(
    () => AudioPlayerBloc(
      repository: getIt<AudioRepository>(),
      settings: getIt<SettingsCubit>(),
    ),
  );

  getIt.registerFactory<PlaylistBloc>(
    () => PlaylistBloc(),
  );
}
