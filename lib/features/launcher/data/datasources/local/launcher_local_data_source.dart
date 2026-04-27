import 'package:flutter/services.dart';
import 'package:installed_apps/app_info.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/models/app_info_model.dart';

abstract class LauncherBaseLocalDataSource {
  Future<List<AppInfoModel>> getInstalledApps();
  Future<void> launchApp(String packageName);
  Future<List<String>> getFavoriteApps();
  Future<List<String>> toggleFavoriteApp(String packageName);
}

class LauncherLocalDataSource implements LauncherBaseLocalDataSource {
  static const _favoritesKey = 'favorite_apps';

  final SharedPreferences prefs;

  LauncherLocalDataSource({required this.prefs});

  @override
  Future<List<AppInfoModel>> getInstalledApps() async {
    final List<AppInfo> apps =
        await InstalledApps.getInstalledApps(false, true);
    final models = apps.map((app) {
      Uint8List? iconBytes;
      try {
        iconBytes = app.icon;
      } catch (_) {}
      return AppInfoModel.fromInstalledApp(
        name: app.name,
        packageName: app.packageName,
        icon: iconBytes,
      );
    }).toList();
    models.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return models;
  }

  @override
  Future<void> launchApp(String packageName) async {
    await InstalledApps.startApp(packageName);
  }

  @override
  Future<List<String>> getFavoriteApps() async {
    return prefs.getStringList(_favoritesKey) ?? [];
  }

  @override
  Future<List<String>> toggleFavoriteApp(String packageName) async {
    final favorites = await getFavoriteApps();
    if (favorites.contains(packageName)) {
      favorites.remove(packageName);
    } else {
      favorites.add(packageName);
    }
    await prefs.setStringList(_favoritesKey, favorites);
    return favorites;
  }
}
