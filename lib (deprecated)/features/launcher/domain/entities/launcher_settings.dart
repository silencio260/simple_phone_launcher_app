enum DrawerMode { grid, list, spotlight }

enum BackgroundStyle { amoledGlow, glassmorphism, wallpaper, solidDark }

class LauncherSettings {
  final DrawerMode drawerMode;
  final int homePageCount;
  final bool iosMode;
  final BackgroundStyle backgroundStyle;

  const LauncherSettings({
    this.drawerMode = DrawerMode.grid,
    this.homePageCount = 1,
    this.iosMode = false,
    this.backgroundStyle = BackgroundStyle.amoledGlow,
  });

  LauncherSettings copyWith({
    DrawerMode? drawerMode,
    int? homePageCount,
    bool? iosMode,
    BackgroundStyle? backgroundStyle,
  }) =>
      LauncherSettings(
        drawerMode: drawerMode ?? this.drawerMode,
        homePageCount: (homePageCount ?? this.homePageCount).clamp(1, 5),
        iosMode: iosMode ?? this.iosMode,
        backgroundStyle: backgroundStyle ?? this.backgroundStyle,
      );
}
