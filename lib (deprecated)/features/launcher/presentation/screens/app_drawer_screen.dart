import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:installed_apps/installed_apps.dart';
import '../../../../config/routes_manager.dart';
import '../../../../core/utils/app_colors.dart';
import '../../domain/entities/app_entity.dart';
import '../../domain/entities/launcher_settings.dart';
import '../bloc/launcher_bloc/launcher_bloc.dart';
import '../bloc/settings_cubit/settings_cubit.dart';
import '../bloc/settings_cubit/settings_state.dart';
import '../l10n/launcher_strings.dart';
import '../widgets/app_grid_item.dart';
import '../widgets/glass_card.dart';

class AppDrawerScreen extends StatefulWidget {
  final bool forceSpotlight;

  const AppDrawerScreen({super.key, this.forceSpotlight = false});

  @override
  State<AppDrawerScreen> createState() => _AppDrawerScreenState();
}

class _AppDrawerScreenState extends State<AppDrawerScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    context.read<LauncherBloc>().add(LauncherSearchApps(query));
  }

  void _clearSearch() {
    _searchController.clear();
    context.read<LauncherBloc>().add(const LauncherSearchApps(''));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, settingsState) {
        final mode = widget.forceSpotlight
            ? DrawerMode.spotlight
            : settingsState.settings.drawerMode;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: [
                // Mode toggle chips row
                _ModeToggleRow(currentMode: mode),
                const SizedBox(height: 8),

                // Search bar
                _SearchBar(
                  controller: _searchController,
                  autofocus: mode == DrawerMode.spotlight,
                  onChanged: _onSearch,
                  onClear: _clearSearch,
                ),
                const SizedBox(height: 12),

                // App list based on mode
                Expanded(
                  child: BlocBuilder<LauncherBloc, LauncherState>(
                    builder: (context, launcherState) {
                      if (launcherState is LauncherLoading) {
                        return const Center(
                          child: Text(
                            LauncherStrings.loadingApps,
                            style: TextStyle(color: AppColors.secondary),
                          ),
                        );
                      }

                      if (launcherState is LauncherFailure) {
                        return Center(
                          child: Text(
                            launcherState.message,
                            style: const TextStyle(color: AppColors.secondary),
                          ),
                        );
                      }

                      if (launcherState is! LauncherLoaded) {
                        return const SizedBox.shrink();
                      }

                      final apps = launcherState.filteredApps;
                      if (apps.isEmpty) {
                        return const Center(
                          child: Text(
                            LauncherStrings.noResults,
                            style: TextStyle(color: AppColors.secondary),
                          ),
                        );
                      }

                      switch (mode) {
                        case DrawerMode.grid:
                          return _GridDrawer(
                            apps: apps,
                            launcherState: launcherState,
                          );
                        case DrawerMode.list:
                          return _ListDrawer(
                            apps: apps,
                            launcherState: launcherState,
                          );
                        case DrawerMode.spotlight:
                          return _GridDrawer(
                            apps: apps,
                            launcherState: launcherState,
                          );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ──────────────────────────────────────────────────────────────────
// Mode Toggle
// ──────────────────────────────────────────────────────────────────

class _ModeToggleRow extends StatelessWidget {
  final DrawerMode currentMode;

  const _ModeToggleRow({required this.currentMode});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          _ModeChip(
            icon: Icons.grid_view_rounded,
            label: LauncherStrings.modeGrid,
            selected: currentMode == DrawerMode.grid,
            onTap: () =>
                context.read<SettingsCubit>().setDrawerMode(DrawerMode.grid),
          ),
          const SizedBox(width: 8),
          _ModeChip(
            icon: Icons.view_list_rounded,
            label: LauncherStrings.modeList,
            selected: currentMode == DrawerMode.list,
            onTap: () =>
                context.read<SettingsCubit>().setDrawerMode(DrawerMode.list),
          ),
          const SizedBox(width: 8),
          _ModeChip(
            icon: Icons.search_rounded,
            label: LauncherStrings.modeSpotlight,
            selected: currentMode == DrawerMode.spotlight,
            onTap: () => context.read<SettingsCubit>().setDrawerMode(
              DrawerMode.spotlight,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => Navigator.pushNamed(context, Routes.settings),
            child: GlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(8),
              child: const Icon(
                Icons.settings_rounded,
                size: 18,
                color: AppColors.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        borderRadius: 20,
        glassColor: selected
            ? AppColors.accent.withValues(alpha: 0.25)
            : AppColors.glassWhite,
        borderColor: selected
            ? AppColors.accent.withValues(alpha: 0.5)
            : AppColors.glassBorder,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? AppColors.accent : AppColors.secondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: selected ? AppColors.accent : AppColors.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────
// Search Bar
// ──────────────────────────────────────────────────────────────────

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final bool autofocus;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchBar({
    required this.controller,
    required this.autofocus,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassCard(
        borderRadius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: AppColors.secondary,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                autofocus: autofocus,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w300,
                ),
                decoration: const InputDecoration(
                  hintText: LauncherStrings.searchHint,
                  hintStyle: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 15,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: onChanged,
              ),
            ),
            ValueListenableBuilder(
              valueListenable: controller,
              builder: (_, value, __) => value.text.isNotEmpty
                  ? GestureDetector(
                      onTap: onClear,
                      child: const Icon(
                        Icons.clear_rounded,
                        color: AppColors.secondary,
                        size: 18,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────
// Grid Drawer
// ──────────────────────────────────────────────────────────────────

class _GridDrawer extends StatelessWidget {
  final List<AppEntity> apps;
  final LauncherLoaded launcherState;

  const _GridDrawer({required this.apps, required this.launcherState});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 16,
        crossAxisSpacing: 4,
        childAspectRatio: 0.75,
      ),
      itemCount: apps.length,
      itemBuilder: (context, index) {
        final app = apps[index];
        return AppGridItem(
              app: app,
              onTap: () {
                HapticFeedback.lightImpact();
                context.read<LauncherBloc>().add(
                  LauncherLaunchApp(app.packageName),
                );
              },
              onLongPress: () => _showAppOptions(context, app, launcherState),
            )
            .animate(delay: Duration(milliseconds: min(index, 20) * 30))
            .fadeIn(duration: 280.ms)
            .slideY(begin: 0.15, curve: Curves.easeOut);
      },
    );
  }
}

// ──────────────────────────────────────────────────────────────────
// List Drawer (alphabetical sections)
// ──────────────────────────────────────────────────────────────────

class _ListDrawer extends StatelessWidget {
  final List<AppEntity> apps;
  final LauncherLoaded launcherState;

  const _ListDrawer({required this.apps, required this.launcherState});

  List<_ListItem> _buildItems(List<AppEntity> apps) {
    final items = <_ListItem>[];
    String? lastLetter;
    for (final app in apps) {
      final letter = app.name.isNotEmpty ? app.name[0].toUpperCase() : '#';
      if (letter != lastLetter) {
        items.add(_ListItem.header(letter));
        lastLetter = letter;
      }
      items.add(_ListItem.app(app));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildItems(apps);
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item.isHeader) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              item.letter!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.accent.withValues(alpha: 0.8),
                letterSpacing: 1,
              ),
            ),
          );
        }

        final app = item.app!;
        final isFavorite = launcherState.favoritePackageNames.contains(
          app.packageName,
        );

        return InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            context.read<LauncherBloc>().add(
              LauncherLaunchApp(app.packageName),
            );
          },
          onLongPress: () => _showAppOptions(context, app, launcherState),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _SmallIcon(icon: app.icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    app.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: AppColors.primary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isFavorite)
                  const Icon(Icons.star, color: AppColors.accent, size: 14),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ListItem {
  final bool isHeader;
  final String? letter;
  final AppEntity? app;

  _ListItem.header(this.letter) : isHeader = true, app = null;

  _ListItem.app(this.app) : isHeader = false, letter = null;
}

class _SmallIcon extends StatelessWidget {
  final dynamic icon;

  const _SmallIcon({this.icon});

  @override
  Widget build(BuildContext context) {
    if (icon != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(
          icon,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          cacheWidth: 80,
        ),
      );
    }
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.searchFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.android, color: AppColors.secondary, size: 22),
    );
  }
}

// ──────────────────────────────────────────────────────────────────
// App options bottom sheet (shared by grid + list)
// ──────────────────────────────────────────────────────────────────

void _showAppOptions(
  BuildContext context,
  AppEntity app,
  LauncherLoaded state,
) {
  HapticFeedback.mediumImpact();
  final isFavorite = state.favoritePackageNames.contains(app.packageName);
  final dockFull = state.dockPackageNames.length >= 5;
  final inDock = state.dockPackageNames.contains(app.packageName);

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => BlocProvider.value(
      value: context.read<LauncherBloc>(),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      if (app.icon != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            app.icon!,
                            width: 36,
                            height: 36,
                            cacheWidth: 80,
                          ),
                        )
                      else
                        const Icon(Icons.android, color: AppColors.secondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          app.name,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: AppColors.divider, height: 1),
                // Favorite toggle
                Builder(
                  builder: (ctx) => ListTile(
                    leading: Icon(
                      isFavorite ? Icons.star : Icons.star_border,
                      color: isFavorite
                          ? AppColors.accent
                          : AppColors.secondary,
                    ),
                    title: Text(
                      isFavorite
                          ? LauncherStrings.removeFavorite
                          : LauncherStrings.addFavorite,
                      style: const TextStyle(color: AppColors.primary),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      ctx.read<LauncherBloc>().add(
                        LauncherToggleFavorite(app.packageName),
                      );
                    },
                  ),
                ),
                // Dock toggle
                if (!inDock && !dockFull)
                  Builder(
                    builder: (ctx) => ListTile(
                      leading: const Icon(
                        Icons.dock,
                        color: AppColors.secondary,
                      ),
                      title: const Text(
                        LauncherStrings.addToDock,
                        style: TextStyle(color: AppColors.primary),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        ctx.read<LauncherBloc>().add(
                          LauncherAddToDock(app.packageName),
                        );
                      },
                    ),
                  ),
                if (inDock)
                  Builder(
                    builder: (ctx) => ListTile(
                      leading: const Icon(
                        Icons.remove_circle_outline,
                        color: AppColors.secondary,
                      ),
                      title: const Text(
                        LauncherStrings.removeFromDock,
                        style: TextStyle(color: AppColors.primary),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        ctx.read<LauncherBloc>().add(
                          LauncherRemoveFromDock(app.packageName),
                        );
                      },
                    ),
                  ),
                if (!inDock && dockFull)
                  const ListTile(
                    leading: Icon(Icons.dock, color: AppColors.secondary),
                    title: Text(
                      LauncherStrings.dockFull,
                      style: TextStyle(color: AppColors.secondary),
                    ),
                  ),
                // App info
                ListTile(
                  leading: const Icon(
                    Icons.info_outline,
                    color: AppColors.secondary,
                  ),
                  title: const Text(
                    LauncherStrings.openAppInfo,
                    style: TextStyle(color: AppColors.primary),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    InstalledApps.openSettings(app.packageName);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
