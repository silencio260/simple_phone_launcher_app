enum DrawerMode { grid, list, spotlight }

class LauncherSettings {
  final DrawerMode drawerMode;
  final int homePageCount;

  const LauncherSettings({
    this.drawerMode = DrawerMode.grid,
    this.homePageCount = 1,
  });

  LauncherSettings copyWith({DrawerMode? drawerMode, int? homePageCount}) =>
      LauncherSettings(
        drawerMode: drawerMode ?? this.drawerMode,
        homePageCount: (homePageCount ?? this.homePageCount).clamp(1, 5),
      );
}
