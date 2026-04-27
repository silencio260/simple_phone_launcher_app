import 'package:simple_phone_launcher_app/container_injector.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/launcher_local_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/repositories/launcher_repo.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_base_repo.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_favorite_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_installed_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/launch_app_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/toggle_favorite_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';

void initLauncher() {
  sl.registerLazySingleton<LauncherBaseLocalDataSource>(
    () => LauncherLocalDataSource(prefs: sl()),
  );

  sl.registerLazySingleton<LauncherBaseRepo>(
    () => LauncherRepo(localDataSource: sl()),
  );

  sl.registerLazySingleton<GetInstalledAppsUseCase>(
    () => GetInstalledAppsUseCase(repo: sl()),
  );

  sl.registerLazySingleton<LaunchAppUseCase>(
    () => LaunchAppUseCase(repo: sl()),
  );

  sl.registerLazySingleton<GetFavoriteAppsUseCase>(
    () => GetFavoriteAppsUseCase(repo: sl()),
  );

  sl.registerLazySingleton<ToggleFavoriteUseCase>(
    () => ToggleFavoriteUseCase(repo: sl()),
  );

  sl.registerFactory<LauncherBloc>(
    () => LauncherBloc(
      getInstalledAppsUseCase: sl(),
      launchAppUseCase: sl(),
      getFavoriteAppsUseCase: sl(),
      toggleFavoriteUseCase: sl(),
    ),
  );
}
