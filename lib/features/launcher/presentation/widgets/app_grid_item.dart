import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';

class AppGridItem extends StatefulWidget {
  final AppEntity app;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double iconSize;
  final bool showLabel;

  const AppGridItem({
    super.key,
    required this.app,
    required this.onTap,
    this.onLongPress,
    this.iconSize = 52,
    this.showLabel = true,
  });

  @override
  State<AppGridItem> createState() => _AppGridItemState();
}

class _AppGridItemState extends State<AppGridItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _pressed = true);
        HapticFeedback.lightImpact();
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? 0.88 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AppIcon(icon: widget.app.icon, size: widget.iconSize),
            if (widget.showLabel) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: widget.iconSize + 12,
                child: Text(
                  widget.app.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: AppColors.primary,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  final dynamic icon;
  final double size;

  const _AppIcon({this.icon, required this.size});

  @override
  Widget build(BuildContext context) {
    if (icon != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.memory(
          icon,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: 80,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.searchFill,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: Icon(Icons.android, color: AppColors.secondary, size: size * 0.55),
    );
  }
}
