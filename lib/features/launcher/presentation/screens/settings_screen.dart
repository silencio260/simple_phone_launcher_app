import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/settings_cubit/settings_cubit.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/settings_cubit/settings_state.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/l10n/launcher_strings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/glass_card.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.gradientBottom,
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: GlassCard(
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: AppColors.primary, size: 18),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text(
                    LauncherStrings.settingsTitle,
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.gradientTop, AppColors.gradientBottom],
          ),
        ),
        child: BlocBuilder<SettingsCubit, SettingsState>(
          builder: (context, state) {
            return ListView(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 80,
                left: 16,
                right: 16,
                bottom: 32,
              ),
              children: [
                _SectionHeader(label: 'ANDROID MODE'),
                const SizedBox(height: 8),
                _BackgroundStyleSection(current: state.settings.backgroundStyle),
                const SizedBox(height: 12),
                _DrawerModeSection(currentMode: state.settings.drawerMode),
                const SizedBox(height: 12),
                _HomePagesSection(count: state.settings.homePageCount),
                const SizedBox(height: 24),
                _SectionHeader(label: 'IOS MODE'),
                const SizedBox(height: 8),
                _IosModeSection(enabled: state.settings.iosMode),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DrawerModeSection extends StatelessWidget {
  final DrawerMode currentMode;

  const _DrawerModeSection({required this.currentMode});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            LauncherStrings.drawerModeLabel,
            style: TextStyle(
              color: AppColors.secondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _ModeOption(
                icon: Icons.grid_view_rounded,
                label: LauncherStrings.modeGrid,
                selected: currentMode == DrawerMode.grid,
                onTap: () => context
                    .read<SettingsCubit>()
                    .setDrawerMode(DrawerMode.grid),
              ),
              const SizedBox(width: 10),
              _ModeOption(
                icon: Icons.view_list_rounded,
                label: LauncherStrings.modeList,
                selected: currentMode == DrawerMode.list,
                onTap: () => context
                    .read<SettingsCubit>()
                    .setDrawerMode(DrawerMode.list),
              ),
              const SizedBox(width: 10),
              _ModeOption(
                icon: Icons.search_rounded,
                label: LauncherStrings.modeSpotlight,
                selected: currentMode == DrawerMode.spotlight,
                onTap: () => context
                    .read<SettingsCubit>()
                    .setDrawerMode(DrawerMode.spotlight),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.6)
                  : Colors.white.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? AppColors.accent : AppColors.secondary,
                size: 22,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: selected ? AppColors.accent : AppColors.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomePagesSection extends StatelessWidget {
  final int count;

  const _HomePagesSection({required this.count});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  LauncherStrings.homePagesLabel,
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.8,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'swipe left/right between pages',
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ),
          _CountControl(
            count: count,
            onDecrement: () =>
                context.read<SettingsCubit>().setHomePageCount(count - 1),
            onIncrement: () =>
                context.read<SettingsCubit>().setHomePageCount(count + 1),
          ),
        ],
      ),
    );
  }
}

class _IosModeSection extends StatelessWidget {
  final bool enabled;

  const _IosModeSection({required this.enabled});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  LauncherStrings.iosModeLabel,
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.8,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  LauncherStrings.iosModeDescription,
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: enabled,
            onChanged: (v) => context.read<SettingsCubit>().setIosMode(v),
            activeThumbColor: AppColors.accent,
          ),
        ],
      ),
    );
  }
}

class _CountControl extends StatelessWidget {
  final int count;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _CountControl({
    required this.count,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ControlButton(
          icon: Icons.remove,
          onTap: count > 1 ? onDecrement : null,
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$count',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        _ControlButton(
          icon: Icons.add,
          onTap: count < 5 ? onIncrement : null,
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _ControlButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: enabled
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: enabled ? 0.15 : 0.05),
            width: 1,
          ),
        ),
        child: Icon(
          icon,
          size: 16,
          color: enabled ? AppColors.primary : AppColors.secondary,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 2),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.secondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _BackgroundStyleSection extends StatelessWidget {
  final BackgroundStyle current;

  const _BackgroundStyleSection({required this.current});

  static const _options = [
    (BackgroundStyle.amoledGlow, Icons.auto_awesome_rounded, 'AMOLED Glow'),
    (BackgroundStyle.glassmorphism, Icons.blur_on_rounded, 'Glassmorphism'),
    (BackgroundStyle.wallpaper, Icons.wallpaper_rounded, 'Wallpaper'),
    (BackgroundStyle.solidDark, Icons.circle_rounded, 'Solid Dark'),
  ];

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BACKGROUND STYLE',
            style: TextStyle(
              color: AppColors.secondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: _options.map((opt) {
              final (style, icon, label) = opt;
              final selected = current == style;
              return Expanded(
                child: GestureDetector(
                  onTap: () => context
                      .read<SettingsCubit>()
                      .setBackgroundStyle(style),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.accent.withValues(alpha: 0.2)
                          : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? AppColors.accent.withValues(alpha: 0.6)
                            : Colors.white.withValues(alpha: 0.08),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          icon,
                          color: selected
                              ? AppColors.accent
                              : AppColors.secondary,
                          size: 20,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            color: selected
                                ? AppColors.accent
                                : AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
