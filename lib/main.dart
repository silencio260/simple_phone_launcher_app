import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/bloc_observer.dart';
import 'package:simple_phone_launcher_app/container_injector.dart';
import 'package:simple_phone_launcher_app/my_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await initApp();
  Bloc.observer = AppBlocObserver();
  runApp(const MyApp());
}
