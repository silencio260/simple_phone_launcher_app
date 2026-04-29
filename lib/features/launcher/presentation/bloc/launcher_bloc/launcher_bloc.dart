import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/settings_local_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_dock_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_favorite_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_installed_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/launch_app_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/save_dock_apps_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/toggle_favorite_usecase.dart';

part 'launcher_event.dart';
part 'launcher_state.dart';

class LauncherBloc extends Bloc<LauncherEvent, LauncherState> {
  final GetInstalledAppsUseCase getInstalledAppsUseCase;
  final LaunchAppUseCase launchAppUseCase;
  final GetFavoriteAppsUseCase getFavoriteAppsUseCase;
  final ToggleFavoriteUseCase toggleFavoriteUseCase;
  final GetDockAppsUseCase getDockAppsUseCase;
  final SaveDockAppsUseCase saveDockAppsUseCase;
  final SettingsBaseLocalDataSource settingsDataSource;

  static const int _maxDockSlots = 5;

  LauncherBloc({
    required this.getInstalledAppsUseCase,
    required this.launchAppUseCase,
    required this.getFavoriteAppsUseCase,
    required this.toggleFavoriteUseCase,
    required this.getDockAppsUseCase,
    required this.saveDockAppsUseCase,
    required this.settingsDataSource,
  }) : super(const LauncherInitial()) {
    on<LauncherLoadApps>(_onLoadApps);
    on<LauncherSearchApps>(_onSearchApps);
    on<LauncherLaunchApp>(_onLaunchApp);
    on<LauncherToggleFavorite>(_onToggleFavorite);
    on<LauncherAddToDock>(_onAddToDock);
    on<LauncherRemoveFromDock>(_onRemoveFromDock);
    on<LauncherToggleIosHidden>(_onToggleIosHidden);
  }

  Future<void> _onLoadApps(
    LauncherLoadApps event,
    Emitter<LauncherState> emit,
  ) async {
    emit(const LauncherLoading());

    final results = await Future.wait([
      getInstalledAppsUseCase(const NoParams()),
      getFavoriteAppsUseCase(const NoParams()),
      getDockAppsUseCase(const NoParams()),
      settingsDataSource.getIosHiddenPackages(),
    ]);

    final appsResult = results[0] as dynamic;
    final favResult = results[1] as dynamic;
    final dockResult = results[2] as dynamic;
    final hiddenPackages = results[3] as List<String>;

    List<AppEntity>? apps;
    List<String>? favorites;
    List<String>? dockApps;
    String? errorMsg;

    appsResult.fold(
      (f) => errorMsg = f.message,
      (a) => apps = a as List<AppEntity>,
    );
    if (errorMsg != null) {
      emit(LauncherFailure(errorMsg!));
      return;
    }

    favResult.fold(
      (f) => favorites = [],
      (f) => favorites = f as List<String>,
    );

    dockResult.fold(
      (f) => dockApps = [],
      (d) => dockApps = d as List<String>,
    );

    emit(LauncherLoaded(
      allApps: apps!,
      filteredApps: apps!,
      favoritePackageNames: favorites!,
      dockPackageNames: dockApps!,
      iosHiddenPackages: hiddenPackages,
    ));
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

  Future<void> _onAddToDock(
    LauncherAddToDock event,
    Emitter<LauncherState> emit,
  ) async {
    final current = state;
    if (current is! LauncherLoaded) return;
    if (current.dockPackageNames.length >= _maxDockSlots) return;
    if (current.dockPackageNames.contains(event.packageName)) return;

    final updated = [...current.dockPackageNames, event.packageName];
    await saveDockAppsUseCase(updated);
    emit(current.copyWith(dockPackageNames: updated));
  }

  Future<void> _onRemoveFromDock(
    LauncherRemoveFromDock event,
    Emitter<LauncherState> emit,
  ) async {
    final current = state;
    if (current is! LauncherLoaded) return;

    final updated = current.dockPackageNames
        .where((p) => p != event.packageName)
        .toList();
    await saveDockAppsUseCase(updated);
    emit(current.copyWith(dockPackageNames: updated));
  }

  Future<void> _onToggleIosHidden(
    LauncherToggleIosHidden event,
    Emitter<LauncherState> emit,
  ) async {
    final current = state;
    if (current is! LauncherLoaded) return;

    final hidden = List<String>.from(current.iosHiddenPackages);
    if (hidden.contains(event.packageName)) {
      hidden.remove(event.packageName);
    } else {
      hidden.add(event.packageName);
    }

    await settingsDataSource.saveIosHiddenPackages(hidden);
    emit(current.copyWith(iosHiddenPackages: hidden));
  }
}
