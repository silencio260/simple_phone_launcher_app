import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/l10n/launcher_strings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/app_grid_item.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/glass_card.dart';

class SuggestionsWidget extends StatelessWidget {
  const SuggestionsWidget({super.key});

  static const Map<String, List<String>> _timeSlots = {
    'morning': [
      'com.google.android.calendar',
      'com.android.deskclock',
      'com.google.android.gm',
      'com.microsoft.teams',
      'com.slack',
    ],
    'afternoon': [
      'com.google.android.apps.maps',
      'com.android.chrome',
      'com.instagram.android',
      'com.twitter.android',
      'com.whatsapp',
    ],
    'evening': [
      'com.spotify.music',
      'com.google.android.youtube',
      'com.netflix.mediaclient',
      'com.instagram.android',
      'com.discord',
    ],
    'night': [
      'com.android.deskclock',
      'com.spotify.music',
      'com.instagram.android',
      'com.whatsapp',
      'com.netflix.mediaclient',
    ],
  };

  String _getTimeSlot(int hour) {
    if (hour >= 6 && hour < 12) return 'morning';
    if (hour >= 12 && hour < 17) return 'afternoon';
    if (hour >= 17 && hour < 21) return 'evening';
    return 'night';
  }

  String _getGreeting(int hour) {
    if (hour >= 6 && hour < 12) return LauncherStrings.goodMorning;
    if (hour >= 12 && hour < 17) return LauncherStrings.goodAfternoon;
    if (hour >= 17 && hour < 21) return LauncherStrings.goodEvening;
    return LauncherStrings.goodNight;
  }

  List<AppEntity> _getSuggestions(
    List<AppEntity> allApps,
    List<String> favorites,
    int hour,
  ) {
    final slot = _getTimeSlot(hour);
    final slotPackages = _timeSlots[slot] ?? [];
    final packageSet = allApps.map((a) => a.packageName).toSet();

    final suggestions = <AppEntity>[];

    // 1. Match time-slot packages to installed apps
    for (final pkg in slotPackages) {
      if (packageSet.contains(pkg)) {
        suggestions.add(allApps.firstWhere((a) => a.packageName == pkg));
        if (suggestions.length >= 4) return suggestions;
      }
    }

    // 2. Supplement from favorites
    for (final pkg in favorites) {
      if (!suggestions.any((a) => a.packageName == pkg) &&
          packageSet.contains(pkg)) {
        suggestions.add(allApps.firstWhere((a) => a.packageName == pkg));
        if (suggestions.length >= 4) return suggestions;
      }
    }

    // 3. Fallback to first installed apps alphabetically
    for (final app in allApps) {
      if (!suggestions.any((a) => a.packageName == app.packageName)) {
        suggestions.add(app);
        if (suggestions.length >= 4) return suggestions;
      }
    }

    return suggestions;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LauncherBloc, LauncherState>(
      buildWhen: (prev, curr) =>
          prev.runtimeType != curr.runtimeType ||
          (curr is LauncherLoaded && prev is LauncherLoaded &&
              prev.allApps != curr.allApps),
      builder: (context, state) {
        if (state is! LauncherLoaded) return const SizedBox.shrink();

        final now = DateTime.now();
        final suggestions = _getSuggestions(
          state.allApps,
          state.favoritePackageNames,
          now.hour,
        );

        if (suggestions.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getGreeting(now.hour),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w300,
                    color: AppColors.secondary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: suggestions
                      .map((app) => AppGridItem(
                            app: app,
                            iconSize: 48,
                            showLabel: false,
                            onTap: () => context
                                .read<LauncherBloc>()
                                .add(LauncherLaunchApp(app.packageName)),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
