import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';

class AppGridItem extends StatefulWidget {
  final AppEntity app;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double iconSize;
  final bool showLabel;
  final bool iosMode;

  const AppGridItem({
    super.key,
    required this.app,
    required this.onTap,
    this.onLongPress,
    this.iconSize = 52,
    this.showLabel = true,
    this.iosMode = false,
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
            _LazyAppIcon(
              packageName: widget.app.packageName,
              cachedIcon: widget.app.icon,
              size: widget.iconSize,
              iosMode: widget.iosMode,
            ),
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
                    shadows: [
                      Shadow(color: Colors.black54, blurRadius: 4),
                    ],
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

class _LazyAppIcon extends StatefulWidget {
  final String packageName;
  final dynamic cachedIcon;
  final double size;
  final bool iosMode;

  const _LazyAppIcon({
    required this.packageName,
    required this.cachedIcon,
    required this.size,
    required this.iosMode,
  });

  @override
  State<_LazyAppIcon> createState() => _LazyAppIconState();
}

class _LazyAppIconState extends State<_LazyAppIcon> {
  static final Map<String, Uint8List> _iconCache = {};

  Uint8List? _icon;

  @override
  void initState() {
    super.initState();
    if (widget.cachedIcon != null) {
      _icon = widget.cachedIcon as Uint8List;
    } else if (_iconCache.containsKey(widget.packageName)) {
      _icon = _iconCache[widget.packageName];
    } else {
      _loadIcon();
    }
  }

  Future<void> _loadIcon() async {
    try {
      final info = await InstalledApps.getAppInfo(widget.packageName, null);
      final bytes = info?.icon;
      if (bytes != null) {
        _iconCache[widget.packageName] = bytes;
        if (mounted) setState(() => _icon = bytes);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.iosMode
        ? widget.size / 2
        : widget.size * 0.22;

    if (_icon != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.memory(
          _icon!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          cacheWidth: 80,
        ),
      );
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: AppColors.searchFill,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(Icons.android, color: AppColors.secondary, size: widget.size * 0.55),
    );
  }
}
