import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/app_grid_item.dart';

class IosSearchOverlay extends StatefulWidget {
  final VoidCallback onDismiss;

  const IosSearchOverlay({super.key, required this.onDismiss});

  @override
  State<IosSearchOverlay> createState() => _IosSearchOverlayState();
}

class _IosSearchOverlayState extends State<IosSearchOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnim;
  late final TextEditingController _searchController;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    await _controller.reverse();
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _dismiss,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.55),
        child: SlideTransition(
          position: _slideAnim,
          child: GestureDetector(
            onTap: () {}, // absorb taps inside overlay
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SearchBar(
                      controller: _searchController,
                      onChanged: (q) {
                        setState(() => _query = q);
                        context
                            .read<LauncherBloc>()
                            .add(LauncherSearchApps(q));
                      },
                      onDismiss: _dismiss,
                    ),
                    const SizedBox(height: 16),
                    _SearchResults(query: _query, onDismiss: _dismiss),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onDismiss;

  const _SearchBar({
    required this.controller,
    required this.onChanged,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  autofocus: true,
                  onChanged: onChanged,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  decoration: const InputDecoration(
                    hintText: 'Search',
                    hintStyle: TextStyle(color: Colors.white54),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              GestureDetector(
                onTap: onDismiss,
                child: const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: Colors.white70, fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  final String query;
  final VoidCallback onDismiss;

  const _SearchResults({required this.query, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LauncherBloc, LauncherState>(
      builder: (context, state) {
        if (state is! LauncherLoaded) return const SizedBox.shrink();

        final List<AppEntity> apps;
        if (query.trim().isEmpty) {
          // Show recently used (first 8 alphabetically as placeholder)
          apps = state.allApps.take(8).toList();
        } else {
          apps = state.filteredApps.take(20).toList();
        }

        if (apps.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No results',
              style: TextStyle(color: Colors.white54, fontSize: 15),
            ),
          );
        }

        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 8,
            childAspectRatio: 0.75,
          ),
          itemCount: apps.length,
          itemBuilder: (context, i) => AppGridItem(
            app: apps[i],
            iosMode: true,
            onTap: () {
              onDismiss();
              context
                  .read<LauncherBloc>()
                  .add(LauncherLaunchApp(apps[i].packageName));
            },
          ),
        );
      },
    );
  }
}
