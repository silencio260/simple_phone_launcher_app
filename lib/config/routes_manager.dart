import 'package:flutter/material.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/screens/home_screen.dart';

class Routes {
  static const String home = '/home';
}

class AppRouter {
  static Route? getRoute(RouteSettings settings) {
    switch (settings.name) {
      case Routes.home:
        return MaterialPageRoute(builder: (_) => const HomeScreen());
      default:
        return null;
    }
  }
}
