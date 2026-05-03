part of 'launcher_bloc.dart';

abstract class LauncherEvent extends Equatable {
  const LauncherEvent();
}

class LauncherLoadApps extends LauncherEvent {
  const LauncherLoadApps();

  @override
  List<Object?> get props => [];
}

class LauncherSearchApps extends LauncherEvent {
  final String query;

  const LauncherSearchApps(this.query);

  @override
  List<Object?> get props => [query];
}

class LauncherLaunchApp extends LauncherEvent {
  final String packageName;

  const LauncherLaunchApp(this.packageName);

  @override
  List<Object?> get props => [packageName];
}

class LauncherToggleFavorite extends LauncherEvent {
  final String packageName;

  const LauncherToggleFavorite(this.packageName);

  @override
  List<Object?> get props => [packageName];
}

class LauncherAddToDock extends LauncherEvent {
  final String packageName;

  const LauncherAddToDock(this.packageName);

  @override
  List<Object?> get props => [packageName];
}

class LauncherRemoveFromDock extends LauncherEvent {
  final String packageName;

  const LauncherRemoveFromDock(this.packageName);

  @override
  List<Object?> get props => [packageName];
}

class LauncherToggleIosHidden extends LauncherEvent {
  final String packageName;

  const LauncherToggleIosHidden(this.packageName);

  @override
  List<Object?> get props => [packageName];
}
