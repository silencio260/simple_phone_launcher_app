import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/config/routes_manager.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/settings_cubit/settings_cubit.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/settings_cubit/settings_state.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/screens/app_drawer_screen.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/screens/ios_home_screen.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/dock_widget.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/home_page_widget.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/launcher_background.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final PageController _pageController;
  double? _dragStartY;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    WidgetsBinding.instance.addObserver(this);
    context.read<LauncherBloc>().add(const LauncherLoadApps());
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

  void _openDrawer() {
    HapticFeedback.lightImpact();
    context.read<LauncherBloc>().add(const LauncherSearchApps(''));
    final launcherBloc = context.read<LauncherBloc>();
    final settingsCubit = context.read<SettingsCubit>();
    Navigator.of(context).push(
      _DrawerPageRoute(
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: launcherBloc),
            BlocProvider.value(value: settingsCubit),
          ],
          child: const AppDrawerScreen(),
        ),
      ),
    );
  }

  void _openSpotlight() {
    HapticFeedback.lightImpact();
    context.read<LauncherBloc>().add(const LauncherSearchApps(''));
    final launcherBloc = context.read<LauncherBloc>();
    final settingsCubit = context.read<SettingsCubit>();
    Navigator.of(context).push(
      _DrawerPageRoute(
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: launcherBloc),
            BlocProvider.value(value: settingsCubit),
          ],
          child: const AppDrawerScreen(forceSpotlight: true),
        ),
      ),
    );
  }

  void _onSettingsChanged(SettingsState state) {
    final maxPage = state.settings.homePageCount - 1;
    if (_pageController.hasClients) {
      final currentPage = _pageController.page?.round() ?? 0;
      if (currentPage > maxPage) {
        _pageController.animateToPage(
          maxPage,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      buildWhen: (prev, curr) => prev.settings.iosMode != curr.settings.iosMode,
      builder: (context, settingsState) {
        if (settingsState.settings.iosMode) {
          return const IosHomeScreen();
        }
        return _AndroidHomeScreen(
          pageController: _pageController,
          onOpenDrawer: _openDrawer,
          onOpenSpotlight: _openSpotlight,
          onSettingsChanged: _onSettingsChanged,
          dragStartY: (y) => _dragStartY = y,
          getDragStartY: () => _dragStartY,
        );
      },
    );
  }
}

class _AndroidHomeScreen extends StatelessWidget {
  final PageController pageController;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenSpotlight;
  final ValueChanged<SettingsState> onSettingsChanged;
  final ValueChanged<double> dragStartY;
  final double? Function() getDragStartY;

  const _AndroidHomeScreen({
    required this.pageController,
    required this.onOpenDrawer,
    required this.onOpenSpotlight,
    required this.onSettingsChanged,
    required this.dragStartY,
    required this.getDragStartY,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, __) {},
      child: BlocListener<SettingsCubit, SettingsState>(
        listener: (_, state) => onSettingsChanged(state),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: GestureDetector(
            onVerticalDragStart: (details) {
              dragStartY(details.globalPosition.dy);
            },
            onVerticalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              final startY = getDragStartY() ?? 0;
              final drawerMode =
                  context.read<SettingsCubit>().state.settings.drawerMode;

              if (velocity < -300) {
                onOpenDrawer();
              } else if (velocity > 300 &&
                  startY > 100 &&
                  drawerMode == DrawerMode.spotlight) {
                onOpenSpotlight();
              }
            },
            onLongPress: () =>
                Navigator.pushNamed(context, Routes.settings),
            child: Stack(
              children: [
                // Dynamic background
                const Positioned.fill(child: LauncherBackground()),

                // Home pages with card animation
                BlocBuilder<SettingsCubit, SettingsState>(
                  buildWhen: (p, c) =>
                      p.settings.homePageCount != c.settings.homePageCount,
                  builder: (context, settingsState) {
                    final pageCount = settingsState.settings.homePageCount;
                    return PageView.builder(
                      controller: pageController,
                      itemCount: pageCount,
                      itemBuilder: (_, index) => index == 0
                          ? const HomePageWidget()
                              .animate()
                              .fadeIn(duration: 400.ms)
                              .slideY(
                                begin: 0.04,
                                end: 0,
                                duration: 400.ms,
                                curve: Curves.easeOut,
                              )
                          : const SizedBox.shrink(),
                    );
                  },
                ),

                // Page indicator
                BlocBuilder<SettingsCubit, SettingsState>(
                  buildWhen: (p, c) =>
                      p.settings.homePageCount != c.settings.homePageCount,
                  builder: (context, settingsState) {
                    final pageCount = settingsState.settings.homePageCount;
                    if (pageCount <= 1) return const SizedBox.shrink();
                    return Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: SmoothPageIndicator(
                          controller: pageController,
                          count: pageCount,
                          effect: const WormEffect(
                            dotColor: Colors.white24,
                            activeDotColor: Colors.white,
                            dotHeight: 6,
                            dotWidth: 6,
                            spacing: 6,
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Floating dock
                BlocBuilder<LauncherBloc, LauncherState>(
                  builder: (context, launcherState) {
                    final List<AppEntity> dockApps = [];
                    bool dockFull = false;

                    if (launcherState is LauncherLoaded) {
                      final packageSet = launcherState.allApps
                          .map((a) => a.packageName)
                          .toSet();
                      for (final pkg in launcherState.dockPackageNames) {
                        if (packageSet.contains(pkg)) {
                          dockApps.add(launcherState.allApps
                              .firstWhere((a) => a.packageName == pkg));
                        }
                      }
                      dockFull = launcherState.dockPackageNames.length >= 5;
                    }

                    return Positioned(
                      bottom: MediaQuery.of(context).padding.bottom + 16,
                      left: 20,
                      right: 20,
                      child: DockWidget(
                        dockApps: dockApps,
                        dockFull: dockFull,
                        onDrawerOpen: onOpenDrawer,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerPageRoute extends PageRouteBuilder {
  _DrawerPageRoute({required Widget child})
      : super(
          opaque: true,
          barrierDismissible: true,
          barrierColor: Colors.black.withValues(alpha: 0.6),
          pageBuilder: (_, __, ___) => child,
          transitionsBuilder: (_, animation, __, child) => SlideTransition(
            position: Tween(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.elasticOut),
            ),
            child: child,
          ),
        );
}
