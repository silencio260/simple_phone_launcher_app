part of 'launcher_bloc.dart';

abstract class LauncherState extends Equatable {
  const LauncherState();
}

class LauncherInitial extends LauncherState {
  const LauncherInitial();

  @override
  List<Object?> get props => [];
}

class LauncherLoading extends LauncherState {
  const LauncherLoading();

  @override
  List<Object?> get props => [];
}

class LauncherLoaded extends LauncherState {
  final List<AppEntity> allApps;
  final List<AppEntity> filteredApps;
  final List<String> favoritePackageNames;
  final List<String> dockPackageNames;
  final List<String> iosHiddenPackages;

  const LauncherLoaded({
    required this.allApps,
    required this.filteredApps,
    required this.favoritePackageNames,
    this.dockPackageNames = const [],
    this.iosHiddenPackages = const [],
  });

  LauncherLoaded copyWith({
    List<AppEntity>? allApps,
    List<AppEntity>? filteredApps,
    List<String>? favoritePackageNames,
    List<String>? dockPackageNames,
    List<String>? iosHiddenPackages,
  }) =>
      LauncherLoaded(
        allApps: allApps ?? this.allApps,
        filteredApps: filteredApps ?? this.filteredApps,
        favoritePackageNames: favoritePackageNames ?? this.favoritePackageNames,
        dockPackageNames: dockPackageNames ?? this.dockPackageNames,
        iosHiddenPackages: iosHiddenPackages ?? this.iosHiddenPackages,
      );

  @override
  List<Object?> get props => [allApps, filteredApps, favoritePackageNames, dockPackageNames, iosHiddenPackages];
}

class LauncherFailure extends LauncherState {
  final String message;

  const LauncherFailure(this.message);

  @override
  List<Object?> get props => [message];
}
