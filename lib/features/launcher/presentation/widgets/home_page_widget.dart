import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/app_grid_item.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/clock_widget.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/glass_card.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/suggestions_widget.dart';

class HomePageWidget extends StatelessWidget {
  const HomePageWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: const ClockWidget(),
            ),
          ),
          const SizedBox(height: 12),
          const SuggestionsWidget(),
          const SizedBox(height: 16),
          Expanded(
            child: _FavoritesGrid(),
          ),
          const SizedBox(height: 90),
        ],
      ),
    );
  }
}

class _FavoritesGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LauncherBloc, LauncherState>(
      buildWhen: (prev, curr) {
        if (curr is! LauncherLoaded) return false;
        if (prev is! LauncherLoaded) return true;
        return prev.favoritePackageNames != curr.favoritePackageNames ||
            prev.allApps != curr.allApps;
      },
      builder: (context, state) {
        if (state is! LauncherLoaded) return const SizedBox.shrink();

        final favorites = state.allApps
            .where((app) =>
                state.favoritePackageNames.contains(app.packageName))
            .toList();

        if (favorites.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Opacity(
              opacity: 0.4,
              child: GlassCard(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.apps_rounded,
                          color: AppColors.secondary, size: 32),
                      const SizedBox(height: 10),
                      const Text(
                        'long press an app in the drawer\nto add favorites',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.secondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w300,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 16,
              crossAxisSpacing: 8,
              childAspectRatio: 0.8,
            ),
            itemCount: favorites.length,
            itemBuilder: (context, index) => AppGridItem(
              app: favorites[index],
              onTap: () => context
                  .read<LauncherBloc>()
                  .add(LauncherLaunchApp(favorites[index].packageName)),
              onLongPress: () => _showRemoveOption(context, favorites[index].packageName),
            ),
          ),
        );
      },
    );
  }

  void _showRemoveOption(BuildContext context, String packageName) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ListTile(
              leading: const Icon(Icons.star_border, color: AppColors.secondary),
              title: const Text(
                'remove from favorites',
                style: TextStyle(color: AppColors.primary),
              ),
              onTap: () {
                Navigator.pop(context);
                context
                    .read<LauncherBloc>()
                    .add(LauncherToggleFavorite(packageName));
              },
            ),
          ),
        ),
      ),
    );
  }
}
