import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'config/routes_manager.dart';
import 'config/theme_manager.dart';
import 'container_injector.dart';
import 'features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'features/launcher/presentation/bloc/settings_cubit/settings_cubit.dart';
import 'features/launcher/presentation/screens/home_screen.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<LauncherBloc>(create: (_) => sl<LauncherBloc>()),
        BlocProvider<SettingsCubit>(
          create: (_) => sl<SettingsCubit>()..loadSettings(),
        ),
      ],
      child: MaterialApp(
        title: 'Simple Launcher',
        debugShowCheckedModeBanner: false,
        theme: appTheme,
        onGenerateRoute: AppRouter.getRoute,
        home: const HomeScreen(),
      ),
    );
  }
}
