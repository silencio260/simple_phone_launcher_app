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

enum LauncherMode { nebula, levi, hios }

extension LauncherModeX on LauncherMode {
  String get label => switch (this) {
    LauncherMode.nebula => 'Nebula',
    LauncherMode.levi => 'Levi',
    LauncherMode.hios => 'HiOS',
  };

  String get subtitle => switch (this) {
    LauncherMode.nebula => 'Glass cards and moody gradients',
    LauncherMode.levi => 'Minimal, calm, utility-first layout',
    LauncherMode.hios => 'Bright cards, feed cues, busy energy',
  };

  IconData get icon => switch (this) {
    LauncherMode.nebula => Icons.auto_awesome_rounded,
    LauncherMode.levi => Icons.notes_rounded,
    LauncherMode.hios => Icons.widgets_rounded,
  };
}

class LauncherHomePage extends StatefulWidget {
  const LauncherHomePage({super.key});

  @override
  State<LauncherHomePage> createState() => _LauncherHomePageState();
}

class _LauncherHomePageState extends State<LauncherHomePage>
    with WidgetsBindingObserver {
  static final Map<LauncherMode, LauncherEngine> _engines = {
    for (final engine in const [
      NebulaLauncherEngine(),
      LeviLauncherEngine(),
      HiOSLauncherEngine(),
    ])
      engine.mode: engine,
  };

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
    await prefs.setString(_PrefsKeys.launcherMode, _settings.mode.name);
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

  Future<void> _switchMode(LauncherMode mode) async {
    if (_settings.mode == mode) return;
    setState(() => _settings = _settings.copyWith(mode: mode));
    await _savePrefs();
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
    final slots = switch (_settings.mode) {
      LauncherMode.nebula => (_settings.homeColumns * 2).clamp(6, 12),
      LauncherMode.levi => 6,
      LauncherMode.hios => 8,
    };
    return _pinnedApps.skip(_dockApps.length).take(slots).toList();
  }

  List<AppInfo> get _leviQuickApps => _pinnedApps.take(5).toList();

  List<AppInfo> get _hiosSuggestions =>
      _apps
          .where((app) => !_pinnedPackages.contains(app.packageName))
          .take(3)
          .toList();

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
    final modeTheme = _modeTheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: modeTheme.sheetColor,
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
    final modeTheme = _modeTheme;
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
                decoration: BoxDecoration(
                  color: modeTheme.drawerColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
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
    final modeTheme = _modeTheme;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: modeTheme.sheetColor,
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
                      'Switch between three launcher personalities and keep one shared app library, drawer, and pin system.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _ModeSelector(
                      currentMode: _settings.mode,
                      onSelected:
                          (mode) => update(
                            () => _settings = _settings.copyWith(mode: mode),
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

  _ModeThemeData get _modeTheme => _ModeThemeData.forMode(_settings.mode);
  LauncherEngine get _currentEngine => _engines[_settings.mode]!;

  Widget _buildHomeContent() {
    return _currentEngine.buildHome(
      LauncherEngineScope(
        settings: _settings,
        now: _now,
        apps: _apps,
        loading: _loading,
        pinnedApps: _pinnedApps,
        dockApps: _dockApps,
        homeApps: _homeApps,
        leviQuickApps: _leviQuickApps,
        hiosSuggestions: _hiosSuggestions,
        openDrawer: _openDrawer,
        openCustomizer: _openCustomizer,
        launchApp: _launchApp,
        openAppActions: _openAppActions,
        buildModeSwitcherBar:
            ({bool compact = false}) => _buildModeSwitcherBar(compact: compact),
        buildLoadingOrContent:
            ({required Widget content, bool darkOnLight = false}) =>
                _buildLoadingOrContent(
                  content: content,
                  darkOnLight: darkOnLight,
                ),
      ),
    );
  }

  Widget _buildModeSwitcherBar({bool compact = false}) {
    final modes = LauncherMode.values;
    return Container(
      padding: EdgeInsets.all(compact ? 8 : 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(compact ? 22 : 26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          for (final mode in modes)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _ModeChip(
                  mode: mode,
                  selected: mode == _settings.mode,
                  compact: compact,
                  onTap: () => _switchMode(mode),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoadingOrContent({
    required Widget content,
    bool darkOnLight = false,
  }) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_apps.isEmpty) {
      return _EmptyState(onReload: _loadApps, darkOnLight: darkOnLight);
    }

    return content;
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

    return Scaffold(
      body: Stack(
        children: [
          _Backdrop(mode: _settings.mode),
          SafeArea(
            child: RefreshIndicator(
              color: _modeTheme.accent,
              onRefresh: _loadApps,
              child: _buildHomeContent(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeThemeData {
  const _ModeThemeData({
    required this.accent,
    required this.drawerColor,
    required this.sheetColor,
  });

  final Color accent;
  final Color drawerColor;
  final Color sheetColor;

  factory _ModeThemeData.forMode(LauncherMode mode) {
    return switch (mode) {
      LauncherMode.nebula => const _ModeThemeData(
        accent: Color(0xFF8AB4FF),
        drawerColor: Color(0xFF0E1522),
        sheetColor: Color(0xFF121926),
      ),
      LauncherMode.levi => const _ModeThemeData(
        accent: Color(0xFFB8E36A),
        drawerColor: Color(0xFF101411),
        sheetColor: Color(0xFF0E1210),
      ),
      LauncherMode.hios => const _ModeThemeData(
        accent: Color(0xFF2D8CFF),
        drawerColor: Color(0xFF162241),
        sheetColor: Color(0xFF172648),
      ),
    };
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.mode});

  final LauncherMode mode;

  @override
  Widget build(BuildContext context) {
    return switch (mode) {
      LauncherMode.nebula => const _NebulaBackdrop(),
      LauncherMode.levi => const _LeviBackdrop(),
      LauncherMode.hios => const _HiOSBackdrop(),
    };
  }
}

class _NebulaBackdrop extends StatelessWidget {
  const _NebulaBackdrop();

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

class _LeviBackdrop extends StatelessWidget {
  const _LeviBackdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: const Color(0xFF090B09)),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF141914),
                  const Color(0xFF090B09),
                  const Color(0xFF060706),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 110,
          right: -40,
          child: _GlowOrb(
            size: 180,
            color: const Color(0xFFB8E36A).withValues(alpha: 0.09),
          ),
        ),
        Positioned(
          left: -60,
          bottom: 60,
          child: _GlowOrb(
            size: 220,
            color: const Color(0xFF5A7051).withValues(alpha: 0.08),
          ),
        ),
      ],
    );
  }
}

class _HiOSBackdrop extends StatelessWidget {
  const _HiOSBackdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF3F8FF), Color(0xFFE3EEFF), Color(0xFFFFFFFF)],
            ),
          ),
        ),
        Positioned(
          top: -30,
          left: -10,
          child: _GlowOrb(
            size: 190,
            color: const Color(0xFF64D8FF).withValues(alpha: 0.22),
          ),
        ),
        Positioned(
          top: 180,
          right: -30,
          child: _GlowOrb(
            size: 220,
            color: const Color(0xFF5C7CFA).withValues(alpha: 0.18),
          ),
        ),
        Positioned(
          bottom: -60,
          left: 20,
          child: _GlowOrb(
            size: 240,
            color: const Color(0xFF7AEBB4).withValues(alpha: 0.18),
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

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.currentMode, required this.onSelected});

  final LauncherMode currentMode;
  final ValueChanged<LauncherMode> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Launcher style',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        for (final mode in LauncherMode.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => onSelected(mode),
              child: Ink(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color:
                      mode == currentMode
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color:
                        mode == currentMode
                            ? Colors.white.withValues(alpha: 0.18)
                            : Colors.white.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(mode.icon),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mode.label,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            mode.subtitle,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      mode == currentMode
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color:
                          mode == currentMode
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.45),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.mode,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final LauncherMode mode;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 10 : 12,
        ),
        decoration: BoxDecoration(
          color:
              selected
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color:
                selected
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.transparent,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(mode.icon, size: compact ? 18 : 20),
            const SizedBox(height: 6),
            Text(
              mode.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.title,
    required this.body,
    required this.icon,
    required this.onPrimaryTap,
    required this.onSecondaryTap,
  });

  final String title;
  final String body;
  final IconData icon;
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
            child: Icon(icon, color: const Color(0xFFE9F1FF)),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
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

class _DockContainer extends StatelessWidget {
  const _DockContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: child,
    );
  }
}

class _SearchCard extends StatelessWidget {
  const _SearchCard({
    required this.icon,
    required this.hint,
    this.dense = false,
  });

  final IconData icon;
  final String hint;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 18, vertical: dense ? 14 : 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.68)),
          const SizedBox(width: 12),
          Text(
            hint,
            style: TextStyle(
              fontSize: 15,
              color: Colors.white.withValues(alpha: 0.56),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label, {this.darkOnLight = false});

  final String label;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    final color =
        darkOnLight
            ? const Color(0xFF0E172C).withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.74);

    return Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
        color: color,
      ),
    );
  }
}

class _MiniStatChip extends StatelessWidget {
  const _MiniStatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.56),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _LeviListTile extends StatelessWidget {
  const _LeviListTile({
    required this.app,
    required this.subtitle,
    required this.onTap,
    required this.onLongPress,
  });

  final AppInfo app;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            _AppIcon(packageName: app.packageName, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.54),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.north_east_rounded,
              color: Colors.white.withValues(alpha: 0.68),
            ),
          ],
        ),
      ),
    );
  }
}

class _HiOSMetricCard extends StatelessWidget {
  const _HiOSMetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.tint,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: const Color(0xFF0E172C)),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0E172C).withValues(alpha: 0.68),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0E172C),
            ),
          ),
        ],
      ),
    );
  }
}

class _HiOSTag extends StatelessWidget {
  const _HiOSTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F6FD),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF0E172C),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _HiOSSuggestionTile extends StatelessWidget {
  const _HiOSSuggestionTile({
    required this.app,
    required this.onTap,
    required this.onLongPress,
  });

  final AppInfo app;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            _AppIcon(packageName: app.packageName, size: 50),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0E172C),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap to open or long-press for actions',
                    style: TextStyle(
                      color: const Color(0xFF0E172C).withValues(alpha: 0.58),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF0E172C)),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onReload, this.darkOnLight = false});

  final Future<void> Function() onReload;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    final fg = darkOnLight ? const Color(0xFF0E172C) : Colors.white;
    final bg =
        darkOnLight
            ? Colors.white.withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.06);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Icon(Icons.apps_outage_rounded, size: 42, color: fg),
          const SizedBox(height: 12),
          Text(
            'No apps loaded yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pull to refresh or tap below to try loading installed apps again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: fg.withValues(alpha: 0.7)),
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
    this.darkLabels = false,
  });

  final AppInfo app;
  final double iconSize;
  final double labelSize;
  final bool showLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool darkLabels;

  @override
  Widget build(BuildContext context) {
    final labelColor = darkLabels ? const Color(0xFF0E172C) : Colors.white;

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
                color: labelColor,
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

typedef ModeSwitcherBuilder = Widget Function({bool compact});
typedef LoadingContentBuilder =
    Widget Function({required Widget content, bool darkOnLight});

class LauncherEngineScope {
  const LauncherEngineScope({
    required this.settings,
    required this.now,
    required this.apps,
    required this.loading,
    required this.pinnedApps,
    required this.dockApps,
    required this.homeApps,
    required this.leviQuickApps,
    required this.hiosSuggestions,
    required this.openDrawer,
    required this.openCustomizer,
    required this.launchApp,
    required this.openAppActions,
    required this.buildModeSwitcherBar,
    required this.buildLoadingOrContent,
  });

  final LauncherSettings settings;
  final DateTime now;
  final List<AppInfo> apps;
  final bool loading;
  final List<AppInfo> pinnedApps;
  final List<AppInfo> dockApps;
  final List<AppInfo> homeApps;
  final List<AppInfo> leviQuickApps;
  final List<AppInfo> hiosSuggestions;
  final Future<void> Function() openDrawer;
  final Future<void> Function() openCustomizer;
  final Future<void> Function(String packageName) launchApp;
  final Future<void> Function(AppInfo app) openAppActions;
  final ModeSwitcherBuilder buildModeSwitcherBar;
  final LoadingContentBuilder buildLoadingOrContent;
}

abstract class LauncherEngine {
  const LauncherEngine();

  LauncherMode get mode;
  Widget buildHome(LauncherEngineScope scope);
}

class NebulaLauncherEngine extends LauncherEngine {
  const NebulaLauncherEngine();

  @override
  LauncherMode get mode => LauncherMode.nebula;

  @override
  Widget buildHome(LauncherEngineScope scope) {
    final timeLabel = DateFormat('HH:mm').format(scope.now);
    final dateLabel = DateFormat('EEEE, d MMMM').format(scope.now);

    return ListView(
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
              onPressed: scope.openCustomizer,
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
        ),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: scope.openDrawer,
          child: const _SearchCard(
            icon: Icons.search_rounded,
            hint: 'Search apps',
          ),
        ),
        const SizedBox(height: 18),
        scope.buildModeSwitcherBar(compact: true),
        const SizedBox(height: 22),
        _HeroCard(
          title: 'Nebula launcher',
          body:
              'The original moody launcher in this app. Glass surfaces, fast drawer access, and a focused pinned-home layout.',
          icon: Icons.auto_awesome_rounded,
          onPrimaryTap: scope.openDrawer,
          onSecondaryTap: scope.openCustomizer,
        ),
        const SizedBox(height: 24),
        const _SectionLabel('Pinned Home'),
        const SizedBox(height: 12),
        scope.buildLoadingOrContent(
          content: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: scope.homeApps.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: scope.settings.homeColumns,
              mainAxisSpacing: 18,
              crossAxisSpacing: 14,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (context, index) {
              final app = scope.homeApps[index];
              return _AppTile(
                app: app,
                iconSize: 62 * scope.settings.iconScale,
                labelSize: 11 * scope.settings.labelScale,
                showLabel: scope.settings.showLabels,
                onTap: () => scope.launchApp(app.packageName),
                onLongPress: () => scope.openAppActions(app),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
        _DockContainer(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children:
                scope.dockApps
                    .map(
                      (app) => Expanded(
                        child: Center(
                          child: _IconButtonTile(
                            app: app,
                            size: 58 * scope.settings.iconScale,
                            onTap: () => scope.launchApp(app.packageName),
                            onLongPress: () => scope.openAppActions(app),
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
            onPressed: scope.openDrawer,
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
            label: const Text('Open drawer'),
          ),
        ),
      ],
    );
  }
}

class LeviLauncherEngine extends LauncherEngine {
  const LeviLauncherEngine();

  @override
  LauncherMode get mode => LauncherMode.levi;

  @override
  Widget buildHome(LauncherEngineScope scope) {
    final timeLabel = DateFormat('HH:mm').format(scope.now);
    final dateLabel = DateFormat('EEE, d MMM').format(scope.now).toUpperCase();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Levi',
                style: TextStyle(
                  fontSize: 15,
                  letterSpacing: 3,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ),
            IconButton(
              onPressed: scope.openCustomizer,
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          timeLabel,
          style: const TextStyle(
            fontSize: 68,
            fontWeight: FontWeight.w700,
            height: 0.92,
            letterSpacing: -3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          dateLabel,
          style: TextStyle(
            fontSize: 14,
            letterSpacing: 1.6,
            color: Colors.white.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(height: 20),
        scope.buildModeSwitcherBar(compact: true),
        const SizedBox(height: 20),
        GestureDetector(
          onTap: scope.openDrawer,
          child: const _SearchCard(
            icon: Icons.drag_handle_rounded,
            hint: 'Pull focus, open drawer',
            dense: true,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Today',
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.58),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'A quieter launcher surface with fewer visual interruptions.',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _MiniStatChip(
                    label: 'Pinned',
                    value: '${scope.pinnedApps.length}',
                  ),
                  _MiniStatChip(
                    label: 'Installed',
                    value: '${scope.apps.length}',
                  ),
                  _MiniStatChip(label: 'Engine', value: 'Levi'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const _SectionLabel('Priority apps'),
        const SizedBox(height: 12),
        scope.buildLoadingOrContent(
          content: Column(
            children: [
              for (final app in scope.leviQuickApps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _LeviListTile(
                    app: app,
                    subtitle: app.packageName,
                    onTap: () => scope.launchApp(app.packageName),
                    onLongPress: () => scope.openAppActions(app),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: scope.openDrawer,
                icon: const Icon(Icons.apps_rounded),
                label: const Text('All apps'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: scope.openCustomizer,
                icon: const Icon(Icons.swap_horiz_rounded),
                label: const Text('Switch engine'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class HiOSLauncherEngine extends LauncherEngine {
  const HiOSLauncherEngine();

  @override
  LauncherMode get mode => LauncherMode.hios;

  @override
  Widget buildHome(LauncherEngineScope scope) {
    final timeLabel = DateFormat('h:mm a').format(scope.now);
    final dateLabel = DateFormat('EEEE, MMM d').format(scope.now);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2D8CFF), Color(0xFF4B56F0), Color(0xFF0EA5A4)],
            ),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2B6AF4).withValues(alpha: 0.28),
                blurRadius: 30,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.wb_sunny_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'HiOS style',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: scope.openCustomizer,
                    icon: const Icon(Icons.tune_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                timeLabel,
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                dateLabel,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withValues(alpha: 0.86),
                ),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: scope.openDrawer,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: Colors.white),
                      const SizedBox(width: 10),
                      Text(
                        'Search apps, games, tools',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        scope.buildModeSwitcherBar(),
        const SizedBox(height: 16),
        Row(
          children: const [
            Expanded(
              child: _HiOSMetricCard(
                title: 'Smart Scene',
                value: 'Music picks',
                icon: Icons.music_note_rounded,
                tint: Color(0xFFFFB949),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _HiOSMetricCard(
                title: 'Discovery',
                value: 'New themes',
                icon: Icons.palette_rounded,
                tint: Color(0xFF7AEBB4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.view_carousel_rounded, color: Color(0xFF0E172C)),
                  SizedBox(width: 8),
                  Text(
                    'Zero Screen',
                    style: TextStyle(
                      color: Color(0xFF0E172C),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: const [
                  _HiOSTag(label: 'Trending news'),
                  _HiOSTag(label: 'Popular games'),
                  _HiOSTag(label: 'Top wallpapers'),
                  _HiOSTag(label: 'One-tap cleanup'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionLabel('Recommended apps', darkOnLight: true),
        const SizedBox(height: 12),
        scope.buildLoadingOrContent(
          content: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: scope.homeApps.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 18,
              crossAxisSpacing: 10,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (context, index) {
              final app = scope.homeApps[index];
              return _AppTile(
                app: app,
                iconSize: 60 * scope.settings.iconScale,
                labelSize: 10.5 * scope.settings.labelScale,
                showLabel: scope.settings.showLabels,
                darkLabels: true,
                onTap: () => scope.launchApp(app.packageName),
                onLongPress: () => scope.openAppActions(app),
              );
            },
          ),
          darkOnLight: true,
        ),
        if (scope.hiosSuggestions.isNotEmpty) ...[
          const SizedBox(height: 18),
          const _SectionLabel('Try next', darkOnLight: true),
          const SizedBox(height: 12),
          for (final app in scope.hiosSuggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _HiOSSuggestionTile(
                app: app,
                onTap: () => scope.launchApp(app.packageName),
                onLongPress: () => scope.openAppActions(app),
              ),
            ),
        ],
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF4FF),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            children: [
              for (final app in scope.dockApps)
                Expanded(
                  child: Center(
                    child: _IconButtonTile(
                      app: app,
                      size: 54 * scope.settings.iconScale,
                      onTap: () => scope.launchApp(app.packageName),
                      onLongPress: () => scope.openAppActions(app),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class LauncherSettings {
  const LauncherSettings({
    required this.mode,
    required this.homeColumns,
    required this.drawerColumns,
    required this.iconScale,
    required this.labelScale,
    required this.showLabels,
    required this.compactDrawer,
  });

  final LauncherMode mode;
  final int homeColumns;
  final int drawerColumns;
  final double iconScale;
  final double labelScale;
  final bool showLabels;
  final bool compactDrawer;

  factory LauncherSettings.defaults() {
    return const LauncherSettings(
      mode: LauncherMode.nebula,
      homeColumns: 4,
      drawerColumns: 4,
      iconScale: 1,
      labelScale: 1,
      showLabels: true,
      compactDrawer: false,
    );
  }

  factory LauncherSettings.fromPrefs(SharedPreferences prefs) {
    final modeName = prefs.getString(_PrefsKeys.launcherMode);
    final mode =
        LauncherMode.values.where((m) => m.name == modeName).firstOrNull;

    return LauncherSettings(
      mode: mode ?? LauncherMode.nebula,
      homeColumns: prefs.getInt(_PrefsKeys.homeColumns) ?? 4,
      drawerColumns: prefs.getInt(_PrefsKeys.drawerColumns) ?? 4,
      iconScale: prefs.getDouble(_PrefsKeys.iconScale) ?? 1,
      labelScale: prefs.getDouble(_PrefsKeys.labelScale) ?? 1,
      showLabels: prefs.getBool(_PrefsKeys.showLabels) ?? true,
      compactDrawer: prefs.getBool(_PrefsKeys.compactDrawer) ?? false,
    );
  }

  LauncherSettings copyWith({
    LauncherMode? mode,
    int? homeColumns,
    int? drawerColumns,
    double? iconScale,
    double? labelScale,
    bool? showLabels,
    bool? compactDrawer,
  }) {
    return LauncherSettings(
      mode: mode ?? this.mode,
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
  static const launcherMode = 'launcher_mode';
  static const homeColumns = 'launcher_home_columns';
  static const drawerColumns = 'launcher_drawer_columns';
  static const iconScale = 'launcher_icon_scale';
  static const labelScale = 'launcher_label_scale';
  static const showLabels = 'launcher_show_labels';
  static const compactDrawer = 'launcher_compact_drawer';
}
