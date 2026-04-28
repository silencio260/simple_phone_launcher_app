import 'package:flutter/material.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/screens/home_screen.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/screens/settings_screen.dart';

class Routes {
  static const String home = '/home';
  static const String settings = '/settings';
}

class AppRouter {
  static Route? getRoute(RouteSettings settings) {
    switch (settings.name) {
      case Routes.home:
        return MaterialPageRoute(builder: (_) => const HomeScreen());
      case Routes.settings:
        return MaterialPageRoute(builder: (_) => const SettingsScreen());
      default:
        return null;
    }
  }
}
