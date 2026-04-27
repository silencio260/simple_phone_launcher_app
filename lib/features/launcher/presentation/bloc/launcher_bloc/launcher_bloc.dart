import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_favorite_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_installed_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/launch_app_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/toggle_favorite_usecase.dart';

part 'launcher_event.dart';
part 'launcher_state.dart';

class LauncherBloc extends Bloc<LauncherEvent, LauncherState> {
  final GetInstalledAppsUseCase getInstalledAppsUseCase;
  final LaunchAppUseCase launchAppUseCase;
  final GetFavoriteAppsUseCase getFavoriteAppsUseCase;
  final ToggleFavoriteUseCase toggleFavoriteUseCase;

  LauncherBloc({
    required this.getInstalledAppsUseCase,
    required this.launchAppUseCase,
    required this.getFavoriteAppsUseCase,
    required this.toggleFavoriteUseCase,
  }) : super(const LauncherInitial()) {
    on<LauncherLoadApps>(_onLoadApps);
    on<LauncherSearchApps>(_onSearchApps);
    on<LauncherLaunchApp>(_onLaunchApp);
    on<LauncherToggleFavorite>(_onToggleFavorite);
  }

  Future<void> _onLoadApps(
    LauncherLoadApps event,
    Emitter<LauncherState> emit,
  ) async {
    emit(const LauncherLoading());

    final appsResult = await getInstalledAppsUseCase(const NoParams());
    final favResult = await getFavoriteAppsUseCase(const NoParams());

    appsResult.fold(
      (failure) => emit(LauncherFailure(failure.message)),
      (apps) => favResult.fold(
        (failure) => emit(LauncherFailure(failure.message)),
        (favorites) => emit(LauncherLoaded(
          allApps: apps,
          filteredApps: apps,
          favoritePackageNames: favorites,
        )),
      ),
    );
  }

  void _onSearchApps(
    LauncherSearchApps event,
    Emitter<LauncherState> emit,
  ) {
    final current = state;
    if (current is! LauncherLoaded) return;

    final query = event.query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? current.allApps
        : current.allApps
            .where((app) => app.name.toLowerCase().contains(query))
            .toList();

    emit(current.copyWith(filteredApps: filtered));
  }

  Future<void> _onLaunchApp(
    LauncherLaunchApp event,
    Emitter<LauncherState> emit,
  ) async {
    await launchAppUseCase(event.packageName);
  }

  Future<void> _onToggleFavorite(
    LauncherToggleFavorite event,
    Emitter<LauncherState> emit,
  ) async {
    final result = await toggleFavoriteUseCase(event.packageName);
    result.fold(
      (_) {},
      (favorites) {
        final current = state;
        if (current is LauncherLoaded) {
          emit(current.copyWith(favoritePackageNames: favorites));
        }
      },
    );
  }
}
