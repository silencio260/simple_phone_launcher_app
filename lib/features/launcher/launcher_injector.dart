import 'package:simple_phone_launcher_app/container_injector.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/launcher_local_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/settings_local_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/notification_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/wallpaper_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/repositories/launcher_repo.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/repositories/launcher_settings_repo.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_base_repo.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_settings_base_repo.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_dock_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_favorite_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_installed_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_settings_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/launch_app_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/save_dock_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/save_settings_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/toggle_favorite_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/settings_cubit/settings_cubit.dart';

void initLauncher() {
  // Data sources
  sl.registerLazySingleton<LauncherBaseLocalDataSource>(
    () => LauncherLocalDataSource(prefs: sl()),
  );

  sl.registerLazySingleton<SettingsBaseLocalDataSource>(
    () => SettingsLocalDataSource(prefs: sl()),
  );

  sl.registerLazySingleton<WallpaperDataSource>(
    () => WallpaperDataSource(),
  );

  sl.registerLazySingleton<NotificationDataSource>(
    () => NotificationDataSource(),
  );

  // Repositories
  sl.registerLazySingleton<LauncherBaseRepo>(
    () => LauncherRepo(localDataSource: sl()),
  );

  sl.registerLazySingleton<LauncherSettingsBaseRepo>(
    () => LauncherSettingsRepo(localDataSource: sl()),
  );

  // Launcher use cases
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

  // Settings + dock use cases
  sl.registerLazySingleton<GetSettingsUseCase>(
    () => GetSettingsUseCase(repo: sl()),
  );

  sl.registerLazySingleton<SaveSettingsUseCase>(
    () => SaveSettingsUseCase(repo: sl()),
  );

  sl.registerLazySingleton<GetDockAppsUseCase>(
    () => GetDockAppsUseCase(repo: sl()),
  );

  sl.registerLazySingleton<SaveDockAppsUseCase>(
    () => SaveDockAppsUseCase(repo: sl()),
  );

  // BLoCs / cubits
  sl.registerLazySingleton<SettingsCubit>(
    () => SettingsCubit(
      getSettingsUseCase: sl(),
      saveSettingsUseCase: sl(),
    ),
  );

  sl.registerFactory<LauncherBloc>(
    () => LauncherBloc(
      getInstalledAppsUseCase: sl(),
      launchAppUseCase: sl(),
      getFavoriteAppsUseCase: sl(),
      toggleFavoriteUseCase: sl(),
      getDockAppsUseCase: sl(),
      saveDockAppsUseCase: sl(),
      settingsDataSource: sl(),
    ),
  );
}
