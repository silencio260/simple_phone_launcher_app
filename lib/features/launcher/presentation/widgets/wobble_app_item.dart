import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/app_grid_item.dart';

class WobbleAppItem extends StatefulWidget {
  final AppEntity app;
  final bool editMode;
  final int? badgeCount;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final VoidCallback onLongPress;

  const WobbleAppItem({
    super.key,
    required this.app,
    required this.editMode,
    required this.onTap,
    required this.onRemove,
    required this.onLongPress,
    this.badgeCount,
  });

  @override
  State<WobbleAppItem> createState() => _WobbleAppItemState();
}

class _WobbleAppItemState extends State<WobbleAppItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wobble;
  late final Animation<double> _rotate;

  @override
  void initState() {
    super.initState();
    _wobble = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
    );
    _rotate = Tween<double>(begin: -0.035, end: 0.035).animate(
      CurvedAnimation(parent: _wobble, curve: Curves.easeInOut),
    );
    if (widget.editMode) _startWobble();
  }

  @override
  void didUpdateWidget(WobbleAppItem old) {
    super.didUpdateWidget(old);
    if (widget.editMode && !old.editMode) {
      _startWobble();
    } else if (!widget.editMode && old.editMode) {
      _wobble.stop();
      _wobble.value = 0;
    }
  }

  void _startWobble() {
    _wobble.repeat(reverse: true);
  }

  @override
  void dispose() {
    _wobble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _rotate,
      builder: (context, child) => Transform.rotate(
        angle: widget.editMode ? _rotate.value : 0,
        child: child,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AppGridItem(
            app: widget.app,
            iosMode: true,
            onTap: widget.editMode ? () {} : widget.onTap,
            onLongPress: widget.onLongPress,
          ),

          // Notification badge
          if ((widget.badgeCount ?? 0) > 0)
            Positioned(
              top: -2,
              right: 2,
              child: _Badge(count: widget.badgeCount!),
            ),

          // Remove (X) button in edit mode
          if (widget.editMode)
            Positioned(
              top: -6,
              left: -6,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onRemove();
                },
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close_rounded,
                      size: 14, color: Colors.black),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final int count;

  const _Badge({required this.count});

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          height: 1,
        ),
      ),
    );
  }
}

/// Standalone badge overlay for use outside of WobbleAppItem (Android mode)
class AppBadge extends StatelessWidget {
  final int count;
  final Widget child;

  const AppBadge({super.key, required this.count, required this.child});

  @override
  Widget build(BuildContext context) {
    if (count == 0) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: -2,
          right: 2,
          child: _Badge(count: count),
        ),
      ],
    );
  }
}

/// Utility to compute wobble phase offset per-icon so not all wobble in sync.
double wobbleOffset(int index) => (index % 3) * math.pi / 3;
