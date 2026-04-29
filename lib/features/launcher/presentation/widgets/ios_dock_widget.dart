import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/app_grid_item.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/glass_card.dart';

class IosDockWidget extends StatelessWidget {
  final List<AppEntity> dockApps;

  const IosDockWidget({super.key, required this.dockApps});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(4, (i) {
                final app = i < dockApps.length ? dockApps[i] : null;
                return _IosDockSlot(app: app);
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _IosDockSlot extends StatelessWidget {
  final AppEntity? app;

  const _IosDockSlot({this.app});

  @override
  Widget build(BuildContext context) {
    if (app == null) {
      return const SizedBox(width: 56, height: 56);
    }

    return AppGridItem(
      app: app!,
      iconSize: 56,
      showLabel: false,
      iosMode: true,
      onTap: () =>
          context.read<LauncherBloc>().add(LauncherLaunchApp(app!.packageName)),
      onLongPress: () => _showOptions(context, app!.packageName),
    );
  }

  void _showOptions(BuildContext context, String packageName) {
    HapticFeedback.mediumImpact();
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
              child: ListTile(
                leading: const Icon(Icons.remove_circle_outline,
                    color: Colors.white70),
                title: const Text('remove from dock',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  context
                      .read<LauncherBloc>()
                      .add(LauncherRemoveFromDock(packageName));
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
