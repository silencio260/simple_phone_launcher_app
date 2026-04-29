import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/config/routes_manager.dart';
import 'package:simple_phone_launcher_app/container_injector.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/notification_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/ios_dock_widget.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/ios_search_overlay.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/launcher_background.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/wobble_app_item.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

const int _kColumns = 4;
const int _kRows = 6;
const int _kAppsPerPage = _kColumns * _kRows;

class IosHomeScreen extends StatefulWidget {
  const IosHomeScreen({super.key});

  @override
  State<IosHomeScreen> createState() => _IosHomeScreenState();
}

class _IosHomeScreenState extends State<IosHomeScreen>
    with WidgetsBindingObserver {
  final _pageController = PageController();
  bool _editMode = false;
  bool _searchVisible = false;
  double? _dragStartY;

  final _notificationSource = sl<NotificationDataSource>();
  Map<String, int> _badges = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBadges();
    _notificationSource.badgeStream
        .listen((counts) => setState(() => _badges = counts));
  }

  @override
  void dispose() {
    _pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<LauncherBloc>().add(const LauncherLoadApps());
    }
  }

  Future<void> _loadBadges() async {
    final counts = await _notificationSource.getBadgeCounts();
    if (mounted) setState(() => _badges = counts);
  }

  void _enterEditMode() {
    HapticFeedback.mediumImpact();
    setState(() => _editMode = true);
  }

  void _exitEditMode() => setState(() => _editMode = false);

  void _showSearch() => setState(() => _searchVisible = true);
  void _hideSearch() => setState(() => _searchVisible = false);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, __) {
        if (_editMode) _exitEditMode();
        if (_searchVisible) _hideSearch();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          onTap: _editMode ? _exitEditMode : null,
          onVerticalDragStart: (d) => _dragStartY = d.globalPosition.dy,
          onVerticalDragEnd: (d) {
            final vel = d.primaryVelocity ?? 0;
            final startY = _dragStartY ?? 0;
            // Swipe down from top half → search
            if (vel > 300 && startY < MediaQuery.of(context).size.height * 0.5) {
              _showSearch();
            }
          },
          child: Stack(
            children: [
              // Background (always wallpaper in iOS mode)
              const Positioned.fill(child: LauncherBackground()),

              // Dark scrim in edit mode
              if (_editMode)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.25),
                  ),
                ),

              // App pages
              _SpringboardPages(
                editMode: _editMode,
                badges: _badges,
                pageController: _pageController,
                onEnterEditMode: _enterEditMode,
                onExitEditMode: _exitEditMode,
              ),

              // Page indicator
              _PageIndicator(controller: _pageController),

              // Dock
              _DockArea(),

              // Search overlay (slides from top)
              if (_searchVisible)
                Positioned.fill(
                  child: IosSearchOverlay(onDismiss: _hideSearch),
                ),

              // Settings long-press — tap anywhere in edit mode exits; long press opens settings
              if (!_editMode && !_searchVisible)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onLongPress: () =>
                        Navigator.pushNamed(context, Routes.settings),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpringboardPages extends StatelessWidget {
  final bool editMode;
  final Map<String, int> badges;
  final PageController pageController;
  final VoidCallback onEnterEditMode;
  final VoidCallback onExitEditMode;

  const _SpringboardPages({
    required this.editMode,
    required this.badges,
    required this.pageController,
    required this.onEnterEditMode,
    required this.onExitEditMode,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LauncherBloc, LauncherState>(
      builder: (context, state) {
        if (state is! LauncherLoaded) return const SizedBox.shrink();

        final visibleApps = state.allApps
            .where((a) => !state.iosHiddenPackages.contains(a.packageName))
            .toList();

        final pageCount = (visibleApps.length / _kAppsPerPage).ceil().clamp(1, 99);

        return PageView.builder(
          controller: pageController,
          itemCount: pageCount,
          itemBuilder: (context, pageIndex) {
            final start = pageIndex * _kAppsPerPage;
            final end = (start + _kAppsPerPage).clamp(0, visibleApps.length);
            final pageApps = visibleApps.sublist(start, end);

            return _AppPage(
              apps: pageApps,
              editMode: editMode,
              badges: badges,
              onEnterEditMode: onEnterEditMode,
              onExitEditMode: onExitEditMode,
            );
          },
        );
      },
    );
  }
}

class _AppPage extends StatelessWidget {
  final List<AppEntity> apps;
  final bool editMode;
  final Map<String, int> badges;
  final VoidCallback onEnterEditMode;
  final VoidCallback onExitEditMode;

  const _AppPage({
    required this.apps,
    required this.editMode,
    required this.badges,
    required this.onEnterEditMode,
    required this.onExitEditMode,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _kColumns,
            mainAxisSpacing: 16,
            crossAxisSpacing: 8,
            childAspectRatio: 0.78,
          ),
          itemCount: apps.length,
          itemBuilder: (context, i) => WobbleAppItem(
            app: apps[i],
            editMode: editMode,
            badgeCount: badges[apps[i].packageName] ?? 0,
            onTap: () => context
                .read<LauncherBloc>()
                .add(LauncherLaunchApp(apps[i].packageName)),
            onLongPress: onEnterEditMode,
            onRemove: () => context
                .read<LauncherBloc>()
                .add(LauncherToggleIosHidden(apps[i].packageName)),
          ),
        ),
      ),
    );
  }
}

class _PageIndicator extends StatelessWidget {
  final PageController controller;

  const _PageIndicator({required this.controller});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LauncherBloc, LauncherState>(
      builder: (context, state) {
        if (state is! LauncherLoaded) return const SizedBox.shrink();
        final visible = state.allApps
            .where((a) => !state.iosHiddenPackages.contains(a.packageName))
            .length;
        final pageCount = (visible / _kAppsPerPage).ceil().clamp(1, 99);
        if (pageCount <= 1) return const SizedBox.shrink();

        return Positioned(
          top: MediaQuery.of(context).padding.top + 6,
          left: 0,
          right: 0,
          child: Center(
            child: SmoothPageIndicator(
              controller: controller,
              count: pageCount,
              effect: const WormEffect(
                dotColor: Colors.white38,
                activeDotColor: Colors.white,
                dotHeight: 5,
                dotWidth: 5,
                spacing: 5,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DockArea extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LauncherBloc, LauncherState>(
      builder: (context, state) {
        final List<AppEntity> dockApps = [];
        if (state is LauncherLoaded) {
          final pkgSet = state.allApps.map((a) => a.packageName).toSet();
          for (final pkg in state.dockPackageNames) {
            if (pkgSet.contains(pkg)) {
              dockApps.add(
                  state.allApps.firstWhere((a) => a.packageName == pkg));
            }
          }
        }

        return Positioned(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          left: 0,
          right: 0,
          child: IosDockWidget(dockApps: dockApps),
        );
      },
    );
  }
}
