import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/container_injector.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/wallpaper_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/settings_cubit/settings_cubit.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/settings_cubit/settings_state.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/amoled_glow_background.dart';

class LauncherBackground extends StatelessWidget {
  const LauncherBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      buildWhen: (prev, curr) =>
          prev.settings.backgroundStyle != curr.settings.backgroundStyle,
      builder: (context, state) {
        return switch (state.settings.backgroundStyle) {
          BackgroundStyle.amoledGlow => const AmoledGlowBackground(),
          BackgroundStyle.glassmorphism => const _GradientBackground(),
          BackgroundStyle.wallpaper => const _WallpaperBackground(),
          BackgroundStyle.solidDark => const ColoredBox(color: Colors.black),
        };
      },
    );
  }
}

class _GradientBackground extends StatelessWidget {
  const _GradientBackground();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.gradientTop, AppColors.gradientBottom],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}

class _WallpaperBackground extends StatefulWidget {
  const _WallpaperBackground();

  @override
  State<_WallpaperBackground> createState() => _WallpaperBackgroundState();
}

class _WallpaperBackgroundState extends State<_WallpaperBackground> {
  final _dataSource = sl<WallpaperDataSource>();
  late final Future<dynamic> _future;

  @override
  void initState() {
    super.initState();
    _future = _dataSource.getWallpaper();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData && snap.data != null) {
          return Image.memory(
            snap.data!,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          );
        }
        return const _GradientBackground();
      },
    );
  }
}
