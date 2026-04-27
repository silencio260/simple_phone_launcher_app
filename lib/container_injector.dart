import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_phone_launcher_app/features/launcher/launcher_injector.dart';

final sl = GetIt.instance;

Future<void> initApp() async {
  await _initCore();
  initLauncher();
}

Future<void> _initCore() async {
  final prefs = await SharedPreferences.getInstance();
  sl.registerLazySingleton<SharedPreferences>(() => prefs);
}
