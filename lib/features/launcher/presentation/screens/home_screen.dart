import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/l10n/launcher_strings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/screens/app_drawer_screen.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/clock_widget.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/favorite_app_item.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<LauncherBloc>().add(const LauncherLoadApps());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<LauncherBloc>().add(const LauncherLoadApps());
    }
  }

  void _openAppDrawer() {
    HapticFeedback.lightImpact();
    // Reset any prior search when opening drawer
    context.read<LauncherBloc>().add(const LauncherSearchApps(''));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: context.read<LauncherBloc>(),
        child: DraggableScrollableSheet(
          initialChildSize: 0.92,
          maxChildSize: 1.0,
          minChildSize: 0.5,
          expand: false,
          builder: (_, ctrl) => AppDrawerScreen(scrollController: ctrl),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, __) {},
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: GestureDetector(
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -200) {
              _openAppDrawer();
            }
          },
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 48),
                  const ClockWidget(),
                  const Spacer(),
                  _FavoriteAppsList(),
                  const SizedBox(height: 24),
                  _SwipeUpHint(onTap: _openAppDrawer),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoriteAppsList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LauncherBloc, LauncherState>(
      builder: (context, state) {
        if (state is! LauncherLoaded) return const SizedBox.shrink();

        final favorites = state.allApps
            .where((app) =>
                state.favoritePackageNames.contains(app.packageName))
            .toList();

        if (favorites.isEmpty) {
          return Opacity(
            opacity: 0.35,
            child: Text(
              LauncherStrings.longPressHint,
              style: const TextStyle(
                color: AppColors.secondary,
                fontSize: 13,
                fontWeight: FontWeight.w300,
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: favorites
              .map((app) => FavoriteAppItem(app: app))
              .toList(),
        );
      },
    );
  }
}

class _SwipeUpHint extends StatelessWidget {
  final VoidCallback onTap;

  const _SwipeUpHint({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: const Opacity(
        opacity: 0.35,
        child: Column(
          children: [
            Icon(
              Icons.keyboard_arrow_up_rounded,
              color: AppColors.secondary,
              size: 22,
            ),
            SizedBox(height: 2),
            Text(
              LauncherStrings.swipeUpHint,
              style: TextStyle(
                color: AppColors.secondary,
                fontSize: 13,
                fontWeight: FontWeight.w300,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
