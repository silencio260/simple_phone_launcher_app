import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/l10n/launcher_strings.dart';

class FavoriteAppItem extends StatelessWidget {
  final AppEntity app;

  const FavoriteAppItem({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        context.read<LauncherBloc>().add(LauncherLaunchApp(app.packageName));
      },
      onLongPress: () {
        HapticFeedback.mediumImpact();
        _showOptions(context);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          app.name,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w300,
            color: AppColors.primary,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.secondary.withAlpha(80),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                app.name,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const Divider(color: AppColors.divider),
            ListTile(
              leading: const Icon(Icons.star_border, color: AppColors.secondary),
              title: const Text(
                LauncherStrings.removeFavorite,
                style: TextStyle(color: AppColors.primary),
              ),
              onTap: () {
                Navigator.pop(context);
                context
                    .read<LauncherBloc>()
                    .add(LauncherToggleFavorite(app.packageName));
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
