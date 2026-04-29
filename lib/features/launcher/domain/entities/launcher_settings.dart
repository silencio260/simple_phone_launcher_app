enum DrawerMode { grid, list, spotlight }

class LauncherSettings {
  final DrawerMode drawerMode;
  final int homePageCount;
  final bool iosMode;

  const LauncherSettings({
    this.drawerMode = DrawerMode.grid,
    this.homePageCount = 1,
    this.iosMode = false,
  });

  LauncherSettings copyWith({DrawerMode? drawerMode, int? homePageCount, bool? iosMode}) =>
      LauncherSettings(
        drawerMode: drawerMode ?? this.drawerMode,
        homePageCount: (homePageCount ?? this.homePageCount).clamp(1, 5),
        iosMode: iosMode ?? this.iosMode,
      );
}
