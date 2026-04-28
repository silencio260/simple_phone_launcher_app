import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/l10n/launcher_strings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/app_grid_item.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/glass_card.dart';

class DockWidget extends StatelessWidget {
  final List<AppEntity> dockApps;
  final VoidCallback onDrawerOpen;
  final bool dockFull;

  const DockWidget({
    super.key,
    required this.dockApps,
    required this.onDrawerOpen,
    required this.dockFull,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderRadius: 40,
      glassColor: AppColors.dockGlass,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          ...List.generate(5, (i) {
            final app = i < dockApps.length ? dockApps[i] : null;
            return _DockSlot(app: app, dockFull: dockFull);
          }),
          _DrawerButton(onTap: onDrawerOpen),
        ],
      ),
    );
  }
}

class _DockSlot extends StatelessWidget {
  final AppEntity? app;
  final bool dockFull;

  const _DockSlot({this.app, required this.dockFull});

  @override
  Widget build(BuildContext context) {
    if (app == null) {
      return SizedBox(
        width: 48,
        height: 48,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1,
            ),
          ),
        ),
      );
    }

    return AppGridItem(
      app: app!,
      iconSize: 48,
      showLabel: false,
      onTap: () =>
          context.read<LauncherBloc>().add(LauncherLaunchApp(app!.packageName)),
      onLongPress: () => _showDockOptions(context, app!.packageName),
    );
  }

  void _showDockOptions(BuildContext context, String packageName) {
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
                    color: AppColors.secondary),
                title: const Text(
                  LauncherStrings.removeFromDock,
                  style: TextStyle(color: AppColors.primary),
                ),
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

class _DrawerButton extends StatefulWidget {
  final VoidCallback onTap;

  const _DrawerButton({required this.onTap});

  @override
  State<_DrawerButton> createState() => _DrawerButtonState();
}

class _DrawerButtonState extends State<_DrawerButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.88 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: const Icon(
            Icons.grid_view_rounded,
            color: AppColors.primary,
            size: 22,
          ),
        ),
      ),
    );
  }
}
