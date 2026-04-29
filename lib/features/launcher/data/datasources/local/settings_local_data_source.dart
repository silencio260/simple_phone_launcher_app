import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';

abstract class SettingsBaseLocalDataSource {
  Future<LauncherSettings> getSettings();
  Future<void> saveSettings(LauncherSettings settings);
  Future<List<String>> getDockApps();
  Future<void> saveDockApps(List<String> packageNames);
  Future<List<String>> getIosHiddenPackages();
  Future<void> saveIosHiddenPackages(List<String> packageNames);
}

class SettingsLocalDataSource implements SettingsBaseLocalDataSource {
  static const _drawerModeKey = 'launcher_settings_drawer_mode';
  static const _homePagesKey = 'launcher_settings_home_pages';
  static const _iosModeKey = 'launcher_settings_ios_mode';
  static const _backgroundStyleKey = 'launcher_settings_background_style';
  static const _dockAppsKey = 'dock_apps';
  static const _iosHiddenKey = 'ios_hidden_packages';

  final SharedPreferences prefs;
  SettingsLocalDataSource({required this.prefs});

  @override
  Future<LauncherSettings> getSettings() async {
    final modeIndex = prefs.getInt(_drawerModeKey) ?? 0;
    final pageCount = prefs.getInt(_homePagesKey) ?? 1;
    final iosMode = prefs.getBool(_iosModeKey) ?? false;
    final bgIndex = prefs.getInt(_backgroundStyleKey) ?? 0;
    return LauncherSettings(
      drawerMode: DrawerMode.values[modeIndex.clamp(0, DrawerMode.values.length - 1)],
      homePageCount: pageCount.clamp(1, 5),
      iosMode: iosMode,
      backgroundStyle: BackgroundStyle.values[bgIndex.clamp(0, BackgroundStyle.values.length - 1)],
    );
  }

  @override
  Future<void> saveSettings(LauncherSettings settings) async {
    await prefs.setInt(_drawerModeKey, settings.drawerMode.index);
    await prefs.setInt(_homePagesKey, settings.homePageCount);
    await prefs.setBool(_iosModeKey, settings.iosMode);
    await prefs.setInt(_backgroundStyleKey, settings.backgroundStyle.index);
  }

  @override
  Future<List<String>> getDockApps() async =>
      prefs.getStringList(_dockAppsKey) ?? [];

  @override
  Future<void> saveDockApps(List<String> packageNames) async =>
      prefs.setStringList(_dockAppsKey, packageNames);

  @override
  Future<List<String>> getIosHiddenPackages() async =>
      prefs.getStringList(_iosHiddenKey) ?? [];

  @override
  Future<void> saveIosHiddenPackages(List<String> packageNames) async =>
      prefs.setStringList(_iosHiddenKey, packageNames);
}
