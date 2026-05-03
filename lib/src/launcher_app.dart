import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:installed_apps/app_info.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LauncherApp extends StatelessWidget {
  const LauncherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Simple Launcher',
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'SpaceGrotesk',
        scaffoldBackgroundColor: const Color(0xFF0C1018),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFE9F1FF),
          secondary: Color(0xFF8AB4FF),
          surface: Color(0xFF121926),
        ),
        useMaterial3: true,
      ),
      home: const LauncherHomePage(),
    );
  }
}

class LauncherHomePage extends StatefulWidget {
  const LauncherHomePage({super.key});

  @override
  State<LauncherHomePage> createState() => _LauncherHomePageState();
}

class _LauncherHomePageState extends State<LauncherHomePage>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();

  List<AppInfo> _apps = const [];
  Set<String> _pinnedPackages = <String>{};
  LauncherSettings _settings = LauncherSettings.defaults();
  DateTime _now = DateTime.now();

  bool _loading = true;
  Timer? _clockTimer;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startClock();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _searchController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isAndroid) {
      unawaited(_loadApps());
    }
  }

  Future<void> _bootstrap() async {
    await _loadPrefs();
    if (_isAndroid) {
      await _loadApps();
    } else {
      setState(() => _loading = false);
    }
  }

  void _startClock() {
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _settings = LauncherSettings.fromPrefs(prefs);
      _pinnedPackages =
          prefs.getStringList(_PrefsKeys.pinnedApps)?.toSet() ?? {};
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _PrefsKeys.pinnedApps,
      _pinnedPackages.toList(growable: false),
    );
    await prefs.setInt(_PrefsKeys.homeColumns, _settings.homeColumns);
    await prefs.setInt(_PrefsKeys.drawerColumns, _settings.drawerColumns);
    await prefs.setDouble(_PrefsKeys.iconScale, _settings.iconScale);
    await prefs.setDouble(_PrefsKeys.labelScale, _settings.labelScale);
    await prefs.setBool(_PrefsKeys.showLabels, _settings.showLabels);
    await prefs.setBool(_PrefsKeys.compactDrawer, _settings.compactDrawer);
  }

  Future<void> _loadApps() async {
    setState(() => _loading = true);
    try {
      final apps = await InstalledApps.getInstalledApps(true, false);
      apps.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _apps = apps;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _launchApp(String packageName) async {
    HapticFeedback.selectionClick();
    await InstalledApps.startApp(packageName);
  }

  List<AppInfo> get _pinnedApps {
    final pinned =
        _apps
            .where((app) => _pinnedPackages.contains(app.packageName))
            .toList();
    if (pinned.isNotEmpty) return pinned;
    return _apps.take(12).toList();
  }

  List<AppInfo> get _dockApps => _pinnedApps.take(4).toList();

  List<AppInfo> get _homeApps {
    final slots = (_settings.homeColumns * 2).clamp(6, 12);
    return _pinnedApps.skip(_dockApps.length).take(slots).toList();
  }

  Future<void> _togglePinned(AppInfo app) async {
    setState(() {
      if (_pinnedPackages.contains(app.packageName)) {
        _pinnedPackages.remove(app.packageName);
      } else {
        _pinnedPackages.add(app.packageName);
      }
    });
    await _savePrefs();
  }

  Future<void> _openAppActions(AppInfo app) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF121926),
      showDragHandle: true,
      builder: (context) {
        final isPinned = _pinnedPackages.contains(app.packageName);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                _ActionTile(
                  icon: isPinned ? Icons.push_pin_outlined : Icons.push_pin,
                  title: isPinned ? 'Remove from home' : 'Pin to home',
                  onTap: () async {
                    Navigator.pop(context);
                    await _togglePinned(app);
                  },
                ),
                _ActionTile(
                  icon: Icons.play_arrow_rounded,
                  title: 'Open app',
                  onTap: () async {
                    Navigator.pop(context);
                    await _launchApp(app.packageName);
                  },
                ),
                _ActionTile(
                  icon: Icons.info_outline_rounded,
                  title: 'App info',
                  onTap: () async {
                    Navigator.pop(context);
                    await InstalledApps.openSettings(app.packageName);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openDrawer() async {
    _searchController.clear();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final query = _searchController.text.trim().toLowerCase();
            final filtered =
                query.isEmpty
                    ? _apps
                    : _apps
                        .where(
                          (app) =>
                              app.name.toLowerCase().contains(query) ||
                              app.packageName.toLowerCase().contains(query),
                        )
                        .toList();

            return FractionallySizedBox(
              heightFactor: 0.94,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF0E1522),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (_) => setModalState(() {}),
                                decoration: const InputDecoration(
                                  hintText: 'Search apps',
                                  border: InputBorder.none,
                                  prefixIcon: Icon(Icons.search_rounded),
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton.filledTonal(
                            onPressed: () {
                              Navigator.pop(context);
                              _openCustomizer();
                            },
                            icon: const Icon(Icons.tune_rounded),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Text(
                            '${filtered.length} apps',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            _settings.compactDrawer
                                ? Icons.grid_view_rounded
                                : Icons.grid_view_outlined,
                            size: 18,
                            color: Colors.white.withValues(alpha: 0.68),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: _settings.drawerColumns,
                          mainAxisSpacing: 18,
                          crossAxisSpacing: 14,
                          childAspectRatio:
                              _settings.compactDrawer ? 0.76 : 0.68,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final app = filtered[index];
                          return _AppTile(
                            app: app,
                            iconSize: 58 * _settings.iconScale,
                            labelSize: 11 * _settings.labelScale,
                            showLabel: _settings.showLabels,
                            onTap: () => _launchApp(app.packageName),
                            onLongPress: () => _openAppActions(app),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openCustomizer() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121926),
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> update(VoidCallback change) async {
              setState(change);
              setModalState(() {});
              await _savePrefs();
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Launcher setup',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Quick controls inspired by Launcher314, but rebuilt for this Flutter app.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _SliderTile(
                      title: 'Home columns',
                      valueLabel: '${_settings.homeColumns}',
                      value: _settings.homeColumns.toDouble(),
                      min: 3,
                      max: 5,
                      divisions: 2,
                      onChanged:
                          (value) => update(
                            () =>
                                _settings = _settings.copyWith(
                                  homeColumns: value.round(),
                                ),
                          ),
                    ),
                    _SliderTile(
                      title: 'Drawer columns',
                      valueLabel: '${_settings.drawerColumns}',
                      value: _settings.drawerColumns.toDouble(),
                      min: 4,
                      max: 6,
                      divisions: 2,
                      onChanged:
                          (value) => update(
                            () =>
                                _settings = _settings.copyWith(
                                  drawerColumns: value.round(),
                                ),
                          ),
                    ),
                    _SliderTile(
                      title: 'Icon scale',
                      valueLabel: _settings.iconScale.toStringAsFixed(2),
                      value: _settings.iconScale,
                      min: 0.8,
                      max: 1.25,
                      divisions: 9,
                      onChanged:
                          (value) => update(
                            () =>
                                _settings = _settings.copyWith(
                                  iconScale: value,
                                ),
                          ),
                    ),
                    _SliderTile(
                      title: 'Label scale',
                      valueLabel: _settings.labelScale.toStringAsFixed(2),
                      value: _settings.labelScale,
                      min: 0.8,
                      max: 1.3,
                      divisions: 10,
                      onChanged:
                          (value) => update(
                            () =>
                                _settings = _settings.copyWith(
                                  labelScale: value,
                                ),
                          ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      value: _settings.showLabels,
                      onChanged:
                          (value) => update(
                            () =>
                                _settings = _settings.copyWith(
                                  showLabels: value,
                                ),
                          ),
                      title: const Text('Show labels'),
                      subtitle: const Text(
                        'Hide names for a cleaner home screen',
                      ),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.compactDrawer,
                      onChanged:
                          (value) => update(
                            () =>
                                _settings = _settings.copyWith(
                                  compactDrawer: value,
                                ),
                          ),
                      title: const Text('Compact drawer'),
                      subtitle: const Text(
                        'Tighter grid, more apps visible at once',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAndroid) {
      return const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'This launcher is intended to run on Android devices.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final timeLabel = DateFormat('HH:mm').format(_now);
    final dateLabel = DateFormat('EEEE, d MMMM').format(_now);

    return Scaffold(
      body: Stack(
        children: [
          const _Backdrop(),
          SafeArea(
            child: RefreshIndicator(
              color: const Color(0xFF8AB4FF),
              onRefresh: _loadApps,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              timeLabel,
                              style: const TextStyle(
                                fontSize: 54,
                                height: 0.95,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dateLabel,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.white.withValues(alpha: 0.72),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: _openCustomizer,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  GestureDetector(
                    onTap: _openDrawer,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: Colors.white.withValues(alpha: 0.68),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Search apps',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.white.withValues(alpha: 0.56),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _HeroCard(
                    onPrimaryTap: _openDrawer,
                    onSecondaryTap: _openCustomizer,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Pinned Home',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                      color: Colors.white.withValues(alpha: 0.74),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_apps.isEmpty)
                    _EmptyState(onReload: _loadApps)
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _homeApps.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: _settings.homeColumns,
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.72,
                      ),
                      itemBuilder: (context, index) {
                        final app = _homeApps[index];
                        return _AppTile(
                          app: app,
                          iconSize: 62 * _settings.iconScale,
                          labelSize: 11 * _settings.labelScale,
                          showLabel: _settings.showLabels,
                          onTap: () => _launchApp(app.packageName),
                          onLongPress: () => _openAppActions(app),
                        );
                      },
                    ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children:
                          _dockApps
                              .map(
                                (app) => Expanded(
                                  child: Center(
                                    child: _IconButtonTile(
                                      app: app,
                                      size: 58 * _settings.iconScale,
                                      onTap: () => _launchApp(app.packageName),
                                      onLongPress: () => _openAppActions(app),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      onPressed: _openDrawer,
                      icon: const Icon(Icons.keyboard_arrow_up_rounded),
                      label: const Text('Open drawer'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A1019), Color(0xFF111B2C), Color(0xFF090D14)],
            ),
          ),
        ),
        Positioned(
          top: -40,
          right: -30,
          child: _GlowOrb(
            size: 180,
            color: const Color(0xFF77A5FF).withValues(alpha: 0.18),
          ),
        ),
        Positioned(
          left: -70,
          top: 180,
          child: _GlowOrb(
            size: 220,
            color: const Color(0xFF86FFE6).withValues(alpha: 0.10),
          ),
        ),
        Positioned(
          bottom: -40,
          right: 20,
          child: _GlowOrb(
            size: 210,
            color: const Color(0xFFFF8BCB).withValues(alpha: 0.08),
          ),
        ),
      ],
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent]),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onPrimaryTap, required this.onSecondaryTap});

  final VoidCallback onPrimaryTap;
  final VoidCallback onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF8AB4FF).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.grid_view_rounded,
              color: Color(0xFFE9F1FF),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Launcher314 vibe, rebuilt clean.',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Fast drawer access, pinned apps, and one-screen customization without the old messy flow.',
            style: TextStyle(
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onPrimaryTap,
                  child: const Text('Browse apps'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: onSecondaryTap,
                  child: const Text('Customize'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onReload});

  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          const Icon(Icons.apps_outage_rounded, size: 42),
          const SizedBox(height: 12),
          const Text(
            'No apps loaded yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Pull to refresh or tap below to try loading installed apps again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onReload, child: const Text('Reload apps')),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      onTap: onTap,
    );
  }
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(
                valueLabel,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({
    required this.app,
    required this.iconSize,
    required this.labelSize,
    required this.showLabel,
    required this.onTap,
    required this.onLongPress,
  });

  final AppInfo app;
  final double iconSize;
  final double labelSize;
  final bool showLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AppIcon(packageName: app.packageName, size: iconSize),
          if (showLabel) ...[
            const SizedBox(height: 8),
            Text(
              app.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: labelSize,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _IconButtonTile extends StatelessWidget {
  const _IconButtonTile({
    required this.app,
    required this.size,
    required this.onTap,
    required this.onLongPress,
  });

  final AppInfo app;
  final double size;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: _AppIcon(packageName: app.packageName, size: size),
    );
  }
}

class _AppIcon extends StatefulWidget {
  const _AppIcon({required this.packageName, required this.size});

  final String packageName;
  final double size;

  @override
  State<_AppIcon> createState() => _AppIconState();
}

class _AppIconState extends State<_AppIcon> {
  static final Map<String, Uint8List> _iconCache = <String, Uint8List>{};

  Uint8List? _icon;

  @override
  void initState() {
    super.initState();
    _icon = _iconCache[widget.packageName];
    if (_icon == null) {
      unawaited(_loadIcon());
    }
  }

  Future<void> _loadIcon() async {
    try {
      final info = await InstalledApps.getAppInfo(widget.packageName, null);
      final icon = info?.icon;
      if (icon == null || !mounted) return;
      _iconCache[widget.packageName] = icon;
      setState(() => _icon = icon);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(widget.size * 0.28);

    if (_icon != null) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Image.memory(
            _icon!,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            cacheWidth: 120,
          ),
        ),
      );
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: borderRadius,
      ),
      child: Icon(
        Icons.android_rounded,
        size: widget.size * 0.58,
        color: const Color(0xFFE9F1FF),
      ),
    );
  }
}

class LauncherSettings {
  const LauncherSettings({
    required this.homeColumns,
    required this.drawerColumns,
    required this.iconScale,
    required this.labelScale,
    required this.showLabels,
    required this.compactDrawer,
  });

  final int homeColumns;
  final int drawerColumns;
  final double iconScale;
  final double labelScale;
  final bool showLabels;
  final bool compactDrawer;

  factory LauncherSettings.defaults() {
    return const LauncherSettings(
      homeColumns: 4,
      drawerColumns: 4,
      iconScale: 1,
      labelScale: 1,
      showLabels: true,
      compactDrawer: false,
    );
  }

  factory LauncherSettings.fromPrefs(SharedPreferences prefs) {
    return LauncherSettings(
      homeColumns: prefs.getInt(_PrefsKeys.homeColumns) ?? 4,
      drawerColumns: prefs.getInt(_PrefsKeys.drawerColumns) ?? 4,
      iconScale: prefs.getDouble(_PrefsKeys.iconScale) ?? 1,
      labelScale: prefs.getDouble(_PrefsKeys.labelScale) ?? 1,
      showLabels: prefs.getBool(_PrefsKeys.showLabels) ?? true,
      compactDrawer: prefs.getBool(_PrefsKeys.compactDrawer) ?? false,
    );
  }

  LauncherSettings copyWith({
    int? homeColumns,
    int? drawerColumns,
    double? iconScale,
    double? labelScale,
    bool? showLabels,
    bool? compactDrawer,
  }) {
    return LauncherSettings(
      homeColumns: homeColumns ?? this.homeColumns,
      drawerColumns: drawerColumns ?? this.drawerColumns,
      iconScale: iconScale ?? this.iconScale,
      labelScale: labelScale ?? this.labelScale,
      showLabels: showLabels ?? this.showLabels,
      compactDrawer: compactDrawer ?? this.compactDrawer,
    );
  }
}

abstract final class _PrefsKeys {
  static const pinnedApps = 'launcher_pinned_apps';
  static const homeColumns = 'launcher_home_columns';
  static const drawerColumns = 'launcher_drawer_columns';
  static const iconScale = 'launcher_icon_scale';
  static const labelScale = 'launcher_label_scale';
  static const showLabels = 'launcher_show_labels';
  static const compactDrawer = 'launcher_compact_drawer';
}
