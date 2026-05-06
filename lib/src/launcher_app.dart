import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:installed_apps/app_info.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Shared icon cache — populated during preload so icons never buffer on screen.
final Map<String, Uint8List> _appIconCache = {};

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

enum WallpaperStyle { system, aurora, cityLight, freshBlue, ember, gallery }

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

extension WallpaperStyleX on WallpaperStyle {
  String get label => switch (this) {
    WallpaperStyle.system => 'System',
    WallpaperStyle.aurora => 'Aurora',
    WallpaperStyle.cityLight => 'City',
    WallpaperStyle.freshBlue => 'Fresh',
    WallpaperStyle.ember => 'Ember',
    WallpaperStyle.gallery => 'Gallery',
  };

  List<Color> get colors => switch (this) {
    WallpaperStyle.system => const [Color(0xFF0B1020), Color(0xFF111827)],
    WallpaperStyle.aurora => const [
      Color(0xFF11312C),
      Color(0xFF2D8CFF),
      Color(0xFF86EFAC),
    ],
    WallpaperStyle.cityLight => const [
      Color(0xFF101828),
      Color(0xFF334155),
      Color(0xFFF59E0B),
    ],
    WallpaperStyle.freshBlue => const [
      Color(0xFFF8FBFF),
      Color(0xFF9AD7FF),
      Color(0xFF2D8CFF),
    ],
    WallpaperStyle.ember => const [
      Color(0xFF1A1008),
      Color(0xFFB45309),
      Color(0xFFFFE08A),
    ],
    WallpaperStyle.gallery => const [Color(0xFF0B1020), Color(0xFF111827)],
  };

  bool get isLight => this == WallpaperStyle.freshBlue;
}

class LauncherHomePage extends StatefulWidget {
  const LauncherHomePage({super.key});

  @override
  State<LauncherHomePage> createState() => _LauncherHomePageState();
}

class _LauncherHomePageState extends State<LauncherHomePage>
    with WidgetsBindingObserver {
  static const _wallpaperChannel = MethodChannel('launcher/wallpaper');

  static final Map<LauncherMode, LauncherEngine> _engines = {
    for (final engine in const [
      NebulaLauncherEngine(),
      LeviLauncherEngine(),
      HiOSLauncherEngine(),
    ])
      engine.mode: engine,
  };

  final PageController _pageController = PageController(initialPage: 1);

  List<AppInfo> _apps = const [];
  Set<String> _pinnedPackages = <String>{};
  Map<LauncherMode, List<LauncherPageLayout>> _workspaces = {
    for (final mode in LauncherMode.values) mode: LauncherPageLayout.defaults(),
  };
  LauncherSettings _settings = LauncherSettings.defaults();
  DateTime _now = DateTime.now();
  Uint8List? _systemWallpaper;
  Uint8List? _customWallpaperBytes;

  bool _loading = true;
  bool _editing = false;
  int _pageIndex = 1;
  Timer? _clockTimer;
  Timer? _editModeTimer;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
    WidgetsBinding.instance.addObserver(this);
    _startClock();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _editModeTimer?.cancel();
    _pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isAndroid) {
      setState(() => _now = DateTime.now());
      unawaited(_loadApps());
      unawaited(_loadSystemWallpaper());
    }
  }

  Future<void> _bootstrap() async {
    await _loadPrefs();
    unawaited(_loadSystemWallpaper());
    if (_isAndroid) {
      await _loadApps();
    } else {
      setState(() => _loading = false);
    }
  }

  void _startClock() {
    _clockTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    Uint8List? customWallpaper;
    final b64 = prefs.getString(_PrefsKeys.customWallpaperKey);
    if (b64 != null && b64.isNotEmpty) {
      customWallpaper = base64Decode(b64);
    }
    setState(() {
      _settings = LauncherSettings.fromPrefs(prefs);
      _pinnedPackages =
          prefs.getStringList(_PrefsKeys.pinnedApps)?.toSet() ?? {};
      _workspaces = _loadWorkspaces(prefs);
      _customWallpaperBytes = customWallpaper;
    });
  }

  Map<LauncherMode, List<LauncherPageLayout>> _loadWorkspaces(
    SharedPreferences prefs,
  ) {
    return {
      for (final mode in LauncherMode.values)
        mode: LauncherPageLayout.listFromPrefs(
          prefs.getString(_PrefsKeys.workspaceFor(mode)),
          pageCount: _defaultPageCountForMode(mode),
        ),
    };
  }

  void _ensureWorkspaceSeeded(List<AppInfo> apps) {
    if (apps.isEmpty) return;

    for (final mode in LauncherMode.values) {
      final pages = _workspaces[mode] ?? LauncherPageLayout.defaults();
      final hasUserLayout = pages.any(
        (page) => page.packages.any((p) => p != null),
      );
      if (hasUserLayout) continue;

      final seeded = LauncherPageLayout.defaults(
        pageCount: _defaultPageCountForMode(mode),
      );
      final seedPackages = apps
          .take(_seedCountForMode(mode))
          .map((app) => app.packageName);
      var cursor = 0;
      for (final packageName in seedPackages) {
        final pageIndex = cursor ~/ _slotCountForMode(mode);
        final slotIndex = cursor % _slotCountForMode(mode);
        if (pageIndex >= seeded.length) break;
        seeded[pageIndex].packages[slotIndex] = packageName;
        cursor++;
      }

      _workspaces[mode] = seeded;
      _pinnedPackages.addAll(seedPackages);
    }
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
    await prefs.setString(_PrefsKeys.wallpaperStyle, _settings.wallpaper.name);
    if (_customWallpaperBytes != null) {
      await prefs.setString(
        _PrefsKeys.customWallpaperKey,
        base64Encode(_customWallpaperBytes!),
      );
    } else {
      await prefs.remove(_PrefsKeys.customWallpaperKey);
    }
    for (final mode in LauncherMode.values) {
      await prefs.setString(
        _PrefsKeys.workspaceFor(mode),
        jsonEncode(
          (_workspaces[mode] ?? LauncherPageLayout.defaults())
              .map((page) => page.toJson())
              .toList(growable: false),
        ),
      );
    }
  }

  Future<void> _loadApps() async {
    setState(() => _loading = true);
    try {
      final apps = await InstalledApps.getInstalledApps(true, false);
      apps.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _apps = apps;
        _ensureWorkspaceSeeded(apps);
      });
      unawaited(_savePrefs());
      await _preloadIcons(apps);
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _preloadIcons(List<AppInfo> apps) async {
    const batchSize = 8;
    final toLoad =
        apps
            .where((app) => !_appIconCache.containsKey(app.packageName))
            .toList();
    for (var i = 0; i < toLoad.length; i += batchSize) {
      final batch = toLoad.skip(i).take(batchSize);
      await Future.wait(
        batch.map((app) async {
          try {
            final info = await InstalledApps.getAppInfo(app.packageName, null);
            final icon = info?.icon;
            if (icon != null) _appIconCache[app.packageName] = icon;
          } catch (_) {}
        }),
      );
      if (!mounted) return;
    }
  }

  Future<void> _pickGalleryWallpaper() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1440,
      maxHeight: 3200,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _customWallpaperBytes = bytes;
      _settings = _settings.copyWith(wallpaper: WallpaperStyle.gallery);
    });
    await _savePrefs();
  }

  Future<void> _loadSystemWallpaper() async {
    if (!_isAndroid) return;
    try {
      final bytes = await _wallpaperChannel.invokeMethod<Uint8List>(
        'getWallpaper',
      );
      if (!mounted || bytes == null) return;
      setState(() => _systemWallpaper = bytes);
    } catch (_) {}
  }

  Future<void> _changeWallpaper(WallpaperStyle wallpaper) async {
    setState(() => _settings = _settings.copyWith(wallpaper: wallpaper));
    await _savePrefs();

    if (wallpaper == WallpaperStyle.system || !_isAndroid) return;

    try {
      await _wallpaperChannel.invokeMethod<void>('setGeneratedWallpaper', {
        'style': wallpaper.name,
      });
      await _loadSystemWallpaper();
    } catch (_) {}
  }

  Future<void> _launchApp(String packageName) async {
    HapticFeedback.selectionClick();
    await InstalledApps.startApp(packageName);
  }

  Future<void> _switchMode(LauncherMode mode) async {
    if (_settings.mode == mode) return;
    setState(() {
      _settings = _settings.copyWith(mode: mode);
      _editing = false;
      _pageIndex = 1;
    });
    _pageController.jumpToPage(1);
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

  Map<String, AppInfo> get _appByPackage => {
    for (final app in _apps) app.packageName: app,
  };

  List<LauncherPageLayout> get _currentWorkspace =>
      _workspaces[_settings.mode] ?? LauncherPageLayout.defaults();

  int get _visibleWorkspacePageIndex =>
      (_pageIndex - 1).clamp(0, (_currentWorkspace.length - 1).clamp(0, 999));

  int _slotCountForMode(LauncherMode mode) {
    return switch (mode) {
      LauncherMode.nebula => _settings.homeColumns * 5,
      LauncherMode.levi => 8,
      LauncherMode.hios => 16,
    };
  }

  int _defaultPageCountForMode(LauncherMode mode) {
    return switch (mode) {
      LauncherMode.nebula => 3,
      LauncherMode.levi => 2,
      LauncherMode.hios => 4,
    };
  }

  int _seedCountForMode(LauncherMode mode) {
    return switch (mode) {
      LauncherMode.nebula => 18,
      LauncherMode.levi => 8,
      LauncherMode.hios => 24,
    };
  }

  Future<void> _addWorkspacePage() async {
    setState(() {
      final pages = [..._currentWorkspace, LauncherPageLayout.empty()];
      _workspaces = {..._workspaces, _settings.mode: pages};
    });
    await _savePrefs();
  }

  Future<void> _removeCurrentWorkspacePage() async {
    final pages = _currentWorkspace;
    if (pages.length <= 1) return;

    final pageToRemove = _visibleWorkspacePageIndex;
    setState(() {
      final nextPages = [...pages]..removeAt(pageToRemove);
      _workspaces = {..._workspaces, _settings.mode: nextPages};
      _pageIndex = (_pageIndex - 1).clamp(1, nextPages.length);
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(_pageIndex);
    }
    await _savePrefs();
  }

  void _enterEditMode() {
    if (_editing) return;
    HapticFeedback.mediumImpact();
    setState(() => _editing = true);
    _editModeTimer?.cancel();
    _editModeTimer = Timer(const Duration(seconds: 12), _exitEditMode);
  }

  void _exitEditMode() {
    if (!_editing) return;
    _editModeTimer?.cancel();
    _editModeTimer = null;
    setState(() => _editing = false);
  }

  Future<void> _moveWorkspaceApp({
    required String packageName,
    required int pageIndex,
    required int slotIndex,
  }) async {
    final pages = _currentWorkspace.map((page) => page.copy()).toList();
    while (pageIndex >= pages.length) {
      pages.add(LauncherPageLayout.empty());
    }

    // Find the source slot of the dragged app before clearing it
    int? srcPage, srcSlot;
    outer:
    for (var pi = 0; pi < pages.length; pi++) {
      for (var si = 0; si < pages[pi].packages.length; si++) {
        if (pages[pi].packages[si] == packageName) {
          srcPage = pi;
          srcSlot = si;
          break outer;
        }
      }
    }

    // Capture the app currently sitting at the drop target (to swap)
    pages[pageIndex].ensureSlot(slotIndex);
    final displaced = pages[pageIndex].packages[slotIndex];

    // Clear the dragged app from all pages
    for (final page in pages) {
      page.removePackage(packageName);
    }

    // If the target slot had a different app and we know the source, swap it back
    if (displaced != null && displaced != packageName && srcPage != null && srcSlot != null) {
      pages[srcPage].ensureSlot(srcSlot);
      pages[srcPage].packages[srcSlot] = displaced;
    }

    // Place the dragged app at the drop target
    pages[pageIndex].packages[slotIndex] = packageName;

    HapticFeedback.mediumImpact();
    setState(() {
      _pinnedPackages.add(packageName);
      _workspaces = {..._workspaces, _settings.mode: pages};
    });
    _editModeTimer?.cancel();
    _editModeTimer = Timer(const Duration(seconds: 12), _exitEditMode);
    await _savePrefs();
  }

  Future<void> _removeAppFromWorkspace(String packageName) async {
    final pages = _currentWorkspace.map((page) => page.copy()).toList();
    for (final page in pages) {
      page.removePackage(packageName);
    }
    setState(() {
      _pinnedPackages.remove(packageName);
      _workspaces = {..._workspaces, _settings.mode: pages};
    });
    await _savePrefs();
  }

  Future<void> _addAppToFirstEmptySlot(String packageName) async {
    final pages = _currentWorkspace.map((page) => page.copy()).toList();
    for (final page in pages) {
      page.removePackage(packageName);
    }

    final targetPage = _visibleWorkspacePageIndex.clamp(0, pages.length - 1);
    final target = pages[targetPage];
    final slotLimit = _slotCountForMode(_settings.mode);
    var slot = target.firstEmptySlot(limit: slotLimit);
    if (slot == -1) {
      pages.add(LauncherPageLayout.empty());
      slot = 0;
    }

    final pageIndex =
        slot == 0 && target.firstEmptySlot(limit: slotLimit) == -1
            ? pages.length - 1
            : targetPage;
    pages[pageIndex].ensureSlot(slot);
    pages[pageIndex].packages[slot] = packageName;

    setState(() {
      _pinnedPackages.add(packageName);
      _workspaces = {..._workspaces, _settings.mode: pages};
    });
    await _savePrefs();
  }

  void _onHomePageChanged(int index) {
    HapticFeedback.selectionClick();
    setState(() => _pageIndex = index);
  }

  Future<void> _togglePinned(AppInfo app) async {
    if (_pinnedPackages.contains(app.packageName)) {
      await _removeAppFromWorkspace(app.packageName);
    } else {
      await _addAppToFirstEmptySlot(app.packageName);
    }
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
                  title:
                      isPinned
                          ? 'Remove from Home screen'
                          : 'Add to Home screen',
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
    _exitEditMode();
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder:
            (_, __, ___) => _AppDrawerPage(
              apps: _apps,
              settings: _settings,
              mode: _settings.mode,
              theme: _modeTheme,
              systemWallpaper: _systemWallpaper,
              customWallpaperBytes: _customWallpaperBytes,
              launchApp: _launchApp,
              openAppActions: _openAppActions,
              openCustomizer: _openCustomizer,
            ),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      ),
    );
  }

  Future<void> _openWallpaperPicker() async {
    final modeTheme = _modeTheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: modeTheme.sheetColor,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: _WallpaperSelector(
              currentWallpaper: _settings.wallpaper,
              systemWallpaper: _systemWallpaper,
              customWallpaperBytes: _customWallpaperBytes,
              onSelected: (wallpaper) async {
                Navigator.pop(context);
                await _changeWallpaper(wallpaper);
              },
              onPickGallery: () async {
                Navigator.pop(context);
                await _pickGalleryWallpaper();
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _openHomeEditor() async {
    _enterEditMode();
    final modeTheme = _modeTheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: modeTheme.sheetColor,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Home screen editor',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Drag apps to move them, then use the actions below to add pages or change wallpaper.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _addWorkspacePage();
                        },
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('New page'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            _currentWorkspace.length <= 1
                                ? null
                                : () async {
                                  Navigator.pop(context);
                                  await _removeCurrentWorkspacePage();
                                },
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Remove page'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _openWallpaperPicker();
                        },
                        icon: const Icon(Icons.wallpaper_rounded),
                        label: const Text('Wallpaper'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _openCustomizer();
                        },
                        icon: const Icon(Icons.tune_rounded),
                        label: const Text('More setup'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
                    _WallpaperSelector(
                      currentWallpaper: _settings.wallpaper,
                      systemWallpaper: _systemWallpaper,
                      onSelected: (wallpaper) async {
                        await _changeWallpaper(wallpaper);
                        setModalState(() {});
                      },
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
        appByPackage: _appByPackage,
        pinnedApps: _pinnedApps,
        dockApps: _dockApps,
        homeApps: _homeApps,
        leviQuickApps: _leviQuickApps,
        hiosSuggestions: _hiosSuggestions,
        editing: _editing,
        workspacePages: _currentWorkspace,
        pageController: _pageController,
        pageIndex: _pageIndex,
        slotCount: _slotCountForMode(_settings.mode),
        onPageChanged: _onHomePageChanged,
        moveAppToSlot: _moveWorkspaceApp,
        removeAppFromWorkspace: _removeAppFromWorkspace,
        addWorkspacePage: _addWorkspacePage,
        removeCurrentWorkspacePage: _removeCurrentWorkspacePage,
        openDrawer: _openDrawer,
        openHomeEditor: _openHomeEditor,
        openWallpaperPicker: _openWallpaperPicker,
        enterEditMode: _enterEditMode,
        exitEditMode: _exitEditMode,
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
          _WallpaperSurface(
            style: _settings.wallpaper,
            systemWallpaper: _systemWallpaper,
            customWallpaperBytes: _customWallpaperBytes,
          ),
          _Backdrop(mode: _settings.mode, wallpaper: _settings.wallpaper),
          SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onLongPress: _enterEditMode,
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < -600) {
                  unawaited(_openDrawer());
                }
              },
              child: _buildHomeContent(),
            ),
          ),
          if (_editing)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Column(
                  children: [
                    _EditingBanner(
                      darkOnLight: _settings.mode == LauncherMode.hios,
                      currentPage: _visibleWorkspacePageIndex + 1,
                      pageCount: _currentWorkspace.length,
                      onDone: _exitEditMode,
                      onAddPage: _addWorkspacePage,
                      onWallpaper: _openWallpaperPicker,
                    ),
                    const Spacer(),
                    _TrashZone(onRemove: _removeAppFromWorkspace),
                    const SizedBox(height: 8),
                  ],
                ),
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

class _WallpaperSurface extends StatelessWidget {
  const _WallpaperSurface({
    required this.style,
    required this.systemWallpaper,
    this.customWallpaperBytes,
  });

  final WallpaperStyle style;
  final Uint8List? systemWallpaper;
  final Uint8List? customWallpaperBytes;

  @override
  Widget build(BuildContext context) {
    if (style == WallpaperStyle.gallery && customWallpaperBytes != null) {
      return Positioned.fill(
        child: Image.memory(customWallpaperBytes!, fit: BoxFit.cover),
      );
    }

    if (style == WallpaperStyle.system && systemWallpaper != null) {
      return Positioned.fill(
        child: Image.memory(systemWallpaper!, fit: BoxFit.cover),
      );
    }

    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: style.colors,
          ),
        ),
      ),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.mode, required this.wallpaper});

  final LauncherMode mode;
  final WallpaperStyle wallpaper;

  @override
  Widget build(BuildContext context) {
    return switch (mode) {
      LauncherMode.nebula => _NebulaBackdrop(wallpaper: wallpaper),
      LauncherMode.levi => _LeviBackdrop(wallpaper: wallpaper),
      LauncherMode.hios => _HiOSBackdrop(wallpaper: wallpaper),
    };
  }
}

class _NebulaBackdrop extends StatelessWidget {
  const _NebulaBackdrop({required this.wallpaper});

  final WallpaperStyle wallpaper;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF0A1019).withValues(alpha: 0.72),
                const Color(0xFF111B2C).withValues(alpha: 0.62),
                const Color(0xFF090D14).withValues(alpha: 0.78),
              ],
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
  const _LeviBackdrop({required this.wallpaper});

  final WallpaperStyle wallpaper;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: const Color(0xFF090B09).withValues(alpha: 0.72)),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF141914).withValues(alpha: 0.76),
                  const Color(0xFF090B09).withValues(alpha: 0.68),
                  const Color(0xFF060706).withValues(alpha: 0.82),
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
  const _HiOSBackdrop({required this.wallpaper});

  final WallpaperStyle wallpaper;

  @override
  Widget build(BuildContext context) {
    final overlayAlpha = wallpaper.isLight ? 0.42 : 0.26;
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFF3F8FF).withValues(alpha: overlayAlpha),
                const Color(0xFFE3EEFF).withValues(alpha: overlayAlpha),
                Colors.white.withValues(alpha: overlayAlpha + 0.08),
              ],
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

class _WallpaperSelector extends StatelessWidget {
  const _WallpaperSelector({
    required this.currentWallpaper,
    required this.systemWallpaper,
    required this.onSelected,
    this.customWallpaperBytes,
    this.onPickGallery,
  });

  final WallpaperStyle currentWallpaper;
  final Uint8List? systemWallpaper;
  final Uint8List? customWallpaperBytes;
  final ValueChanged<WallpaperStyle> onSelected;
  final VoidCallback? onPickGallery;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Wallpaper',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 116,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: WallpaperStyle.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final wallpaper = WallpaperStyle.values[index];
              final selected = wallpaper == currentWallpaper;
              return GestureDetector(
                onTap:
                    wallpaper == WallpaperStyle.gallery
                        ? onPickGallery
                        : () => onSelected(wallpaper),
                child: SizedBox(
                  width: 86,
                  child: Column(
                    children: [
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color:
                                  selected
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.14),
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: _WallpaperPreview(
                              wallpaper: wallpaper,
                              systemWallpaper: systemWallpaper,
                              customWallpaperBytes: customWallpaperBytes,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        wallpaper.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WallpaperPreview extends StatelessWidget {
  const _WallpaperPreview({
    required this.wallpaper,
    required this.systemWallpaper,
    this.customWallpaperBytes,
  });

  final WallpaperStyle wallpaper;
  final Uint8List? systemWallpaper;
  final Uint8List? customWallpaperBytes;

  @override
  Widget build(BuildContext context) {
    if (wallpaper == WallpaperStyle.gallery) {
      if (customWallpaperBytes != null) {
        return Image.memory(customWallpaperBytes!, fit: BoxFit.cover);
      }
      return const ColoredBox(
        color: Color(0xFF1A1E2A),
        child: Center(
          child: Icon(
            Icons.add_photo_alternate_rounded,
            color: Colors.white54,
            size: 28,
          ),
        ),
      );
    }

    if (wallpaper == WallpaperStyle.system && systemWallpaper != null) {
      return Image.memory(systemWallpaper!, fit: BoxFit.cover);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: wallpaper.colors,
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _EditingBanner extends StatelessWidget {
  const _EditingBanner({
    required this.darkOnLight,
    required this.currentPage,
    required this.pageCount,
    required this.onDone,
    required this.onAddPage,
    required this.onWallpaper,
  });

  final bool darkOnLight;
  final int currentPage;
  final int pageCount;
  final Future<void> Function() onAddPage;
  final Future<void> Function() onWallpaper;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final fg = darkOnLight ? const Color(0xFF0E172C) : Colors.white;
    final bg =
        darkOnLight
            ? Colors.white.withValues(alpha: 0.92)
            : const Color(0xFF091018).withValues(alpha: 0.82);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Editing home screen',
                  style: TextStyle(
                    color: fg,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Page $currentPage of $pageCount',
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.62),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Add page',
            onPressed: onAddPage,
            icon: Icon(Icons.add_box_rounded, color: fg),
          ),
          IconButton(
            tooltip: 'Wallpaper',
            onPressed: onWallpaper,
            icon: Icon(Icons.wallpaper_rounded, color: fg),
          ),
          TextButton(onPressed: onDone, child: const Text('Done')),
        ],
      ),
    );
  }
}

class _TrashZone extends StatefulWidget {
  const _TrashZone({required this.onRemove});

  final Future<void> Function(String packageName) onRemove;

  @override
  State<_TrashZone> createState() => _TrashZoneState();
}

class _TrashZoneState extends State<_TrashZone> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return DragTarget<LauncherDragPayload>(
      onWillAcceptWithDetails: (_) {
        setState(() => _hovering = true);
        return true;
      },
      onLeave: (_) => setState(() => _hovering = false),
      onAcceptWithDetails: (details) {
        setState(() => _hovering = false);
        HapticFeedback.heavyImpact();
        unawaited(widget.onRemove(details.data.packageName));
      },
      builder: (context, candidates, rejected) {
        final active = _hovering || candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutBack,
          height: 64,
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFFFF3B30).withValues(alpha: 0.92)
                : Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: active
                  ? const Color(0xFFFF3B30)
                  : Colors.white.withValues(alpha: 0.22),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: active ? 1.2 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Icon(
                  active
                      ? Icons.delete_forever_rounded
                      : Icons.delete_outline_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                active ? 'Release to remove' : 'Drag here to remove',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: active ? 1.0 : 0.72),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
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

class _DockContainer extends StatelessWidget {
  const _DockContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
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
  const _MiniStatChip({
    required this.label,
    required this.value,
    this.darkOnLight = false,
  });

  final String label;
  final String value;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    final fg = darkOnLight ? const Color(0xFF0E172C) : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color:
            darkOnLight
                ? const Color(0xFF0E172C).withValues(alpha: 0.06)
                : Colors.white.withValues(alpha: 0.06),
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
              color: fg.withValues(alpha: 0.56),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: fg,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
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
  });

  final AppInfo app;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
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

class _AppDrawerPage extends StatefulWidget {
  const _AppDrawerPage({
    required this.apps,
    required this.settings,
    required this.mode,
    required this.theme,
    required this.systemWallpaper,
    required this.launchApp,
    required this.openAppActions,
    required this.openCustomizer,
    this.customWallpaperBytes,
  });

  final List<AppInfo> apps;
  final LauncherSettings settings;
  final LauncherMode mode;
  final _ModeThemeData theme;
  final Uint8List? systemWallpaper;
  final Uint8List? customWallpaperBytes;
  final Future<void> Function(String packageName) launchApp;
  final Future<void> Function(AppInfo app) openAppActions;
  final Future<void> Function() openCustomizer;

  @override
  State<_AppDrawerPage> createState() => _AppDrawerPageState();
}

class _AppDrawerPageState extends State<_AppDrawerPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final filtered =
        query.isEmpty
            ? widget.apps
            : widget.apps
                .where(
                  (app) =>
                      app.name.toLowerCase().contains(query) ||
                      app.packageName.toLowerCase().contains(query),
                )
                .toList();
    final darkOnLight = widget.mode == LauncherMode.hios;
    final foreground = darkOnLight ? const Color(0xFF0E172C) : Colors.white;

    return GestureDetector(
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 600) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: widget.theme.drawerColor,
        body: Stack(
          children: [
            _WallpaperSurface(
              style: widget.settings.wallpaper,
              systemWallpaper: widget.systemWallpaper,
              customWallpaperBytes: widget.customWallpaperBytes,
            ),
            _Backdrop(mode: widget.mode, wallpaper: widget.settings.wallpaper),
            SafeArea(
              child: Column(
                children: [
                  // Drag-down pill handle
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: Center(
                      child: Container(
                        width: 32,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.38),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            autofocus: true,
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(color: foreground, fontSize: 16),
                            decoration: InputDecoration(
                              hintText: 'Search',
                              hintStyle: TextStyle(
                                color: foreground.withValues(alpha: 0.50),
                              ),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: foreground.withValues(alpha: 0.70),
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.14),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: widget.openCustomizer,
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: foreground.withValues(alpha: 0.80),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: widget.settings.drawerColumns,
                        mainAxisSpacing:
                            widget.settings.compactDrawer ? 12 : 18,
                        crossAxisSpacing: 10,
                        childAspectRatio:
                            widget.settings.compactDrawer ? 0.80 : 0.74,
                      ),
                      itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final app = filtered[index];
                      return _AppTile(
                        app: app,
                        iconSize: 64 * widget.settings.iconScale,
                        labelSize: 11 * widget.settings.labelScale,
                        showLabel: widget.settings.showLabels,
                        darkLabels: darkOnLight,
                        onTap: () => widget.launchApp(app.packageName),
                        onLongPress: () => widget.openAppActions(app),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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

class _AppTile extends StatefulWidget {
  const _AppTile({
    required this.app,
    required this.iconSize,
    required this.labelSize,
    required this.showLabel,
    required this.onTap,
    this.onLongPress,
    this.darkLabels = false,
  });

  final AppInfo app;
  final double iconSize;
  final double labelSize;
  final bool showLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool darkLabels;

  @override
  State<_AppTile> createState() => _AppTileState();
}

class _AppTileState extends State<_AppTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final labelColor = widget.darkLabels ? const Color(0xFF0E172C) : Colors.white;

    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.88 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AppIcon(packageName: widget.app.packageName, size: widget.iconSize),
            if (widget.showLabel) ...[
              const SizedBox(height: 8),
              Text(
                widget.app.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: widget.labelSize,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: labelColor,
                ),
              ),
            ],
          ],
        ),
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
  Uint8List? _icon;

  @override
  void initState() {
    super.initState();
    _icon = _appIconCache[widget.packageName];
    if (_icon == null) {
      unawaited(_loadIcon());
    }
  }

  @override
  void didUpdateWidget(_AppIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageName != widget.packageName) {
      _icon = _appIconCache[widget.packageName];
      if (_icon == null) {
        unawaited(_loadIcon());
      }
    }
  }

  Future<void> _loadIcon() async {
    try {
      final info = await InstalledApps.getAppInfo(widget.packageName, null);
      final icon = info?.icon;
      if (icon == null || !mounted) return;
      _appIconCache[widget.packageName] = icon;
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

class LauncherPageLayout {
  LauncherPageLayout({List<String?>? packages})
    : packages = packages ?? List<String?>.filled(24, null);

  final List<String?> packages;

  factory LauncherPageLayout.empty() => LauncherPageLayout();

  static List<LauncherPageLayout> defaults({int pageCount = 3}) {
    return List.generate(pageCount, (_) => LauncherPageLayout.empty());
  }

  static List<LauncherPageLayout> listFromPrefs(
    String? raw, {
    required int pageCount,
  }) {
    if (raw == null || raw.isEmpty) {
      return defaults(pageCount: pageCount);
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return defaults(pageCount: pageCount);
      final pages =
          decoded
              .whereType<Map<String, Object?>>()
              .map(LauncherPageLayout.fromJson)
              .toList();
      return pages.isEmpty ? defaults(pageCount: pageCount) : pages;
    } catch (_) {
      return defaults(pageCount: pageCount);
    }
  }

  factory LauncherPageLayout.fromJson(Map<String, Object?> json) {
    final rawPackages = json['packages'];
    final packages =
        rawPackages is List
            ? rawPackages
                .map((value) => value is String ? value : null)
                .toList()
            : List<String?>.filled(24, null);
    return LauncherPageLayout(packages: packages);
  }

  Map<String, Object?> toJson() => {'packages': packages};

  LauncherPageLayout copy() => LauncherPageLayout(packages: [...packages]);

  void ensureSlot(int slotIndex) {
    while (packages.length <= slotIndex) {
      packages.add(null);
    }
  }

  void removePackage(String packageName) {
    for (var i = 0; i < packages.length; i++) {
      if (packages[i] == packageName) {
        packages[i] = null;
      }
    }
  }

  int firstEmptySlot({required int limit}) {
    for (var i = 0; i < limit; i++) {
      ensureSlot(i);
      if (packages[i] == null) return i;
    }
    return -1;
  }
}

class LauncherDragPayload {
  const LauncherDragPayload({required this.packageName});

  final String packageName;
}

class _WorkspacePager extends StatelessWidget {
  const _WorkspacePager({
    required this.mode,
    required this.scope,
    required this.darkOnLight,
  });

  final LauncherMode mode;
  final LauncherEngineScope scope;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    final totalPages = scope.workspacePages.length + 2;
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              PageView.builder(
                controller: scope.pageController,
                onPageChanged: scope.onPageChanged,
                itemCount: totalPages,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _AssistantPage(
                      mode: mode,
                      scope: scope,
                      darkOnLight: darkOnLight,
                    );
                  }
                  if (index == totalPages - 1) {
                    return _WorkspaceEndPage(
                      mode: mode,
                      scope: scope,
                      darkOnLight: darkOnLight,
                    );
                  }

                  return _WorkspaceGridPage(
                    mode: mode,
                    scope: scope,
                    pageIndex: index - 1,
                    darkOnLight: darkOnLight,
                  );
                },
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 64,
                child: _EdgeScrollZone(
                  direction: -1,
                  pageController: scope.pageController,
                  totalPages: totalPages,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 64,
                child: _EdgeScrollZone(
                  direction: 1,
                  pageController: scope.pageController,
                  totalPages: totalPages,
                ),
              ),
            ],
          ),
        ),
        _PageDots(
          index: scope.pageIndex,
          count: totalPages,
          darkOnLight: darkOnLight,
        ),
      ],
    );
  }
}

class _EdgeScrollZone extends StatefulWidget {
  const _EdgeScrollZone({
    required this.direction,
    required this.pageController,
    required this.totalPages,
  });

  /// -1 for left (prev page), +1 for right (next page).
  final int direction;
  final PageController pageController;
  final int totalPages;

  @override
  State<_EdgeScrollZone> createState() => _EdgeScrollZoneState();
}

class _EdgeScrollZoneState extends State<_EdgeScrollZone> {
  Timer? _timer;
  bool _hovering = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _navigate() {
    final current = widget.pageController.page?.round() ?? 0;
    final next = (current + widget.direction).clamp(0, widget.totalPages - 1);
    if (next != current) {
      widget.pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _scheduleScroll() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 600), () {
      _timer = null;
      if (!mounted || !_hovering) return;
      _navigate();
      _scheduleScroll();
    });
  }

  void _onEnter() {
    _hovering = true;
    if (_timer == null) _scheduleScroll();
  }

  void _onLeave() {
    _hovering = false;
    _timer?.cancel();
    _timer = null;
  }

  @override
  Widget build(BuildContext context) {
    return DragTarget<LauncherDragPayload>(
      onWillAcceptWithDetails: (_) {
        _onEnter();
        return false;
      },
      onLeave: (_) => _onLeave(),
      builder: (context, candidates, rejected) {
        final active = candidates.isNotEmpty || rejected.isNotEmpty;
        return AnimatedOpacity(
          opacity: active ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: widget.direction < 0
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                end: widget.direction < 0
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                colors: [
                  Colors.white.withValues(alpha: 0.18),
                  Colors.transparent,
                ],
              ),
            ),
            child: Center(
              child: Icon(
                widget.direction < 0
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.75),
                size: 30,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WorkspaceGridPage extends StatelessWidget {
  const _WorkspaceGridPage({
    required this.mode,
    required this.scope,
    required this.pageIndex,
    required this.darkOnLight,
  });

  final LauncherMode mode;
  final LauncherEngineScope scope;
  final int pageIndex;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    final page = scope.workspacePages[pageIndex];
    final crossAxisCount = switch (mode) {
      LauncherMode.nebula => scope.settings.homeColumns,
      LauncherMode.levi => 2,
      LauncherMode.hios => 4,
    };
    final childAspectRatio = switch (mode) {
      LauncherMode.nebula => 0.88,
      LauncherMode.levi => 1.18,
      LauncherMode.hios => 0.86,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SectionLabel('Page ${pageIndex + 1}', darkOnLight: darkOnLight),
              const Spacer(),
              IconButton(
                tooltip: 'Remove page',
                onPressed:
                    scope.workspacePages.length <= 1
                        ? null
                        : scope.removeCurrentWorkspacePage,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: darkOnLight ? const Color(0xFF0E172C) : Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: scope.slotCount,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: mode == LauncherMode.levi ? 12 : 16,
                crossAxisSpacing: mode == LauncherMode.levi ? 12 : 10,
                childAspectRatio: childAspectRatio,
              ),
              itemBuilder: (context, slotIndex) {
                final packageName =
                    slotIndex < page.packages.length
                        ? page.packages[slotIndex]
                        : null;
                final app =
                    packageName == null
                        ? null
                        : scope.appByPackage[packageName];

                return _WorkspaceSlot(
                  key: ValueKey('p${pageIndex}_s${slotIndex}_${packageName ?? ''}'),
                  app: app,
                  mode: mode,
                  pageIndex: pageIndex,
                  slotIndex: slotIndex,
                  darkOnLight: darkOnLight,
                  editing: scope.editing,
                  settings: scope.settings,
                  onMove: scope.moveAppToSlot,
                  onRemove: scope.removeAppFromWorkspace,
                  onLaunch: scope.launchApp,
                  onActions: scope.openAppActions,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkspaceSlot extends StatefulWidget {
  const _WorkspaceSlot({
    super.key,
    required this.app,
    required this.mode,
    required this.pageIndex,
    required this.slotIndex,
    required this.darkOnLight,
    required this.editing,
    required this.settings,
    required this.onMove,
    required this.onRemove,
    required this.onLaunch,
    required this.onActions,
  });

  final AppInfo? app;
  final LauncherMode mode;
  final int pageIndex;
  final int slotIndex;
  final bool darkOnLight;
  final bool editing;
  final LauncherSettings settings;
  final Future<void> Function({
    required String packageName,
    required int pageIndex,
    required int slotIndex,
  })
  onMove;
  final Future<void> Function(String packageName) onRemove;
  final Future<void> Function(String packageName) onLaunch;
  final Future<void> Function(AppInfo app) onActions;

  @override
  State<_WorkspaceSlot> createState() => _WorkspaceSlotState();
}

class _WorkspaceSlotState extends State<_WorkspaceSlot> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return DragTarget<LauncherDragPayload>(
      onWillAcceptWithDetails: (_) {
        setState(() => _hovering = true);
        return true;
      },
      onLeave: (_) => setState(() => _hovering = false),
      onAcceptWithDetails: (details) {
        setState(() => _hovering = false);
        unawaited(widget.onMove(
          packageName: details.data.packageName,
          pageIndex: widget.pageIndex,
          slotIndex: widget.slotIndex,
        ));
      },
      builder: (context, candidates, rejected) {
        final hovering = _hovering || candidates.isNotEmpty;

        if (widget.app == null) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: hovering
                  ? Colors.white.withValues(alpha: 0.18)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(
                widget.mode == LauncherMode.hios ? 8 : 18,
              ),
              border: Border.all(
                color: hovering
                    ? Colors.white.withValues(alpha: 0.38)
                    : Colors.transparent,
                width: 1.5,
              ),
            ),
          );
        }

        final appWidget = Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: LongPressDraggable<LauncherDragPayload>(
                data: LauncherDragPayload(packageName: widget.app!.packageName),
                feedback: Material(
                  color: Colors.transparent,
                  child: _AppIcon(
                    packageName: widget.app!.packageName,
                    size: 64 * widget.settings.iconScale,
                  ),
                ),
                childWhenDragging: Opacity(
                  opacity: 0.24,
                  child: _buildApp(),
                ),
                child: _buildApp(),
              ),
            ),
            if (hovering)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      color: Colors.white.withValues(alpha: 0.85),
                      size: 26,
                    ),
                  ),
                ),
              ),
          ],
        );

        return TweenAnimationBuilder<double>(
          tween: Tween(begin: hovering ? 1.0 : 0.88, end: hovering ? 0.88 : 1.0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                widget.mode == LauncherMode.hios ? 8 : 18,
              ),
              boxShadow: hovering
                  ? [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.22),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: appWidget,
          ),
        );
      },
    );
  }

  Widget _buildApp() {
    if (widget.mode == LauncherMode.levi) {
      return _LeviListTile(
        app: widget.app!,
        subtitle: widget.editing ? 'Long-press and drag to move' : 'Tap to open',
        onTap: widget.editing
            ? () => widget.onActions(widget.app!)
            : () => widget.onLaunch(widget.app!.packageName),
      );
    }

    return _AppTile(
      app: widget.app!,
      iconSize: (widget.mode == LauncherMode.hios ? 62 : 66) * widget.settings.iconScale,
      labelSize: (widget.mode == LauncherMode.hios ? 10.5 : 11) * widget.settings.labelScale,
      showLabel: widget.settings.showLabels,
      darkLabels: widget.darkOnLight,
      onTap: widget.editing
          ? () => widget.onActions(widget.app!)
          : () => widget.onLaunch(widget.app!.packageName),
    );
  }
}

class _AssistantPage extends StatelessWidget {
  const _AssistantPage({
    required this.mode,
    required this.scope,
    required this.darkOnLight,
  });

  final LauncherMode mode;
  final LauncherEngineScope scope;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    final fg = darkOnLight ? const Color(0xFF0E172C) : Colors.white;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
      children: [
        _SectionLabel('Search & recent', darkOnLight: darkOnLight),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: scope.openDrawer,
          child: _SearchCard(
            icon: Icons.search_rounded,
            hint:
                mode == LauncherMode.levi
                    ? 'Type to cut through apps'
                    : 'Search apps and recent launches',
            dense: mode == LauncherMode.levi,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color:
                darkOnLight
                    ? Colors.white.withValues(alpha: 0.86)
                    : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(
              mode == LauncherMode.hios ? 8 : 24,
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.manage_search_rounded, color: fg),
              const SizedBox(height: 12),
              Text(
                mode == LauncherMode.hios ? 'Smart hub' : 'Recent and search',
                style: TextStyle(
                  color: fg,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _MiniStatChip(
                    label: 'Apps',
                    value: '${scope.apps.length}',
                    darkOnLight: darkOnLight,
                  ),
                  _MiniStatChip(
                    label: 'Home',
                    value: '${scope.pinnedApps.length}',
                    darkOnLight: darkOnLight,
                  ),
                  _MiniStatChip(
                    label: 'Pages',
                    value: '${scope.workspacePages.length}',
                    darkOnLight: darkOnLight,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionLabel('Recent style picks', darkOnLight: darkOnLight),
        const SizedBox(height: 12),
        for (final app in scope.apps.take(4))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _HiOSSuggestionTile(
              app: app,
              onTap: () => scope.launchApp(app.packageName),
              onLongPress: () => scope.openAppActions(app),
            ),
          ),
      ],
    );
  }
}

class _WorkspaceEndPage extends StatelessWidget {
  const _WorkspaceEndPage({
    required this.mode,
    required this.scope,
    required this.darkOnLight,
  });

  final LauncherMode mode;
  final LauncherEngineScope scope;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    final fg = darkOnLight ? const Color(0xFF0E172C) : Colors.white;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
      children: [
        _SectionLabel('Last page', darkOnLight: darkOnLight),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color:
                darkOnLight
                    ? Colors.white.withValues(alpha: 0.88)
                    : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(
              mode == LauncherMode.hios ? 8 : 26,
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.view_carousel_rounded, color: fg, size: 34),
              const SizedBox(height: 14),
              Text(
                'Home manager',
                style: TextStyle(
                  color: fg,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Add another home page, open the full app drawer, or change the launcher engine and wallpaper.',
                style: TextStyle(
                  color: fg.withValues(alpha: 0.68),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: scope.addWorkspacePage,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add home page'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: scope.openDrawer,
                icon: const Icon(Icons.apps_rounded),
                label: const Text('Open app drawer'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: scope.openCustomizer,
                icon: const Icon(Icons.wallpaper_rounded),
                label: const Text('Launcher and wallpaper'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.index,
    required this.count,
    required this.darkOnLight,
  });

  final int index;
  final int count;
  final bool darkOnLight;

  @override
  Widget build(BuildContext context) {
    // count includes assistant page (0) and end page (last); dots = workspace pages only.
    final dotCount = (count - 2).clamp(0, 99);
    final dotIndex = index - 1; // -1 when on assistant page, dotCount when on end page
    final onAssistant = index == 0;
    final fg = darkOnLight ? const Color(0xFF0E172C) : Colors.white;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedOpacity(
            opacity: onAssistant ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 180),
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(Icons.search_rounded, size: 10, color: fg.withValues(alpha: 0.72)),
            ),
          ),
          for (var i = 0; i < dotCount; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: i == dotIndex ? 22 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: fg.withValues(alpha: i == dotIndex ? 0.78 : 0.28),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
        ],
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
    required this.appByPackage,
    required this.pinnedApps,
    required this.dockApps,
    required this.homeApps,
    required this.leviQuickApps,
    required this.hiosSuggestions,
    required this.editing,
    required this.workspacePages,
    required this.pageController,
    required this.pageIndex,
    required this.slotCount,
    required this.onPageChanged,
    required this.moveAppToSlot,
    required this.removeAppFromWorkspace,
    required this.addWorkspacePage,
    required this.removeCurrentWorkspacePage,
    required this.openDrawer,
    required this.openHomeEditor,
    required this.openWallpaperPicker,
    required this.enterEditMode,
    required this.exitEditMode,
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
  final Map<String, AppInfo> appByPackage;
  final List<AppInfo> pinnedApps;
  final List<AppInfo> dockApps;
  final List<AppInfo> homeApps;
  final List<AppInfo> leviQuickApps;
  final List<AppInfo> hiosSuggestions;
  final bool editing;
  final List<LauncherPageLayout> workspacePages;
  final PageController pageController;
  final int pageIndex;
  final int slotCount;
  final ValueChanged<int> onPageChanged;
  final Future<void> Function({
    required String packageName,
    required int pageIndex,
    required int slotIndex,
  })
  moveAppToSlot;
  final Future<void> Function(String packageName) removeAppFromWorkspace;
  final Future<void> Function() addWorkspacePage;
  final Future<void> Function() removeCurrentWorkspacePage;
  final Future<void> Function() openDrawer;
  final Future<void> Function() openHomeEditor;
  final Future<void> Function() openWallpaperPicker;
  final VoidCallback enterEditMode;
  final VoidCallback exitEditMode;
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
    final showClock = scope.pageIndex == 1;

    return Column(
      children: [
        if (showClock)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
            child: Column(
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
                              fontSize: 50,
                              height: 0.95,
                              fontWeight: FontWeight.w700,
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
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: scope.openDrawer,
                  child: const _SearchCard(
                    icon: Icons.search_rounded,
                    hint: 'Search apps',
                  ),
                ),
              ],
            ),
          )
        else
          const SizedBox(height: 8),
        Expanded(
          child: scope.buildLoadingOrContent(
            content: _WorkspacePager(
              mode: LauncherMode.nebula,
              scope: scope,
              darkOnLight: false,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: _DockContainer(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (int i = 0; i < 4; i++)
                  if (i < scope.dockApps.length)
                    Expanded(
                      child: Center(
                        child: _IconButtonTile(
                          app: scope.dockApps[i],
                          size: 60 * scope.settings.iconScale,
                          onTap: () => scope.launchApp(scope.dockApps[i].packageName),
                          onLongPress: () => scope.openAppActions(scope.dockApps[i]),
                        ),
                      ),
                    )
                  else
                    Expanded(child: SizedBox(width: 60 * scope.settings.iconScale)),
              ],
            ),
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
    final showClock = scope.pageIndex == 1;

    return Column(
      children: [
        if (showClock)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(height: 12),
                Text(
                  timeLabel,
                  style: const TextStyle(
                    fontSize: 60,
                    fontWeight: FontWeight.w700,
                    height: 0.92,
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
              ],
            ),
          )
        else
          const SizedBox(height: 8),
        Expanded(
          child: scope.buildLoadingOrContent(
            content: _WorkspacePager(
              mode: LauncherMode.levi,
              scope: scope,
              darkOnLight: false,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Row(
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
                  icon: const Icon(Icons.wallpaper_rounded),
                  label: const Text('Setup'),
                ),
              ),
            ],
          ),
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
    final showHeader = scope.pageIndex == 1;

    return Column(
      children: [
        if (showHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF2D8CFF),
                    Color(0xFF4B56F0),
                    Color(0xFF0EA5A4),
                  ],
                ),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2B6AF4).withValues(alpha: 0.22),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.wb_sunny_rounded, color: Colors.white),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          timeLabel,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: scope.openCustomizer,
                        icon: const Icon(Icons.tune_rounded, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          dateLabel,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.86),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: scope.openDrawer,
                        icon: const Icon(Icons.apps_rounded, color: Colors.white),
                        label: const Text(
                          'Drawer',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
        else
          const SizedBox(height: 8),
        Expanded(
          child: scope.buildLoadingOrContent(
            darkOnLight: true,
            content: _WorkspacePager(
              mode: LauncherMode.hios,
              scope: scope,
              darkOnLight: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF4FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                for (final app in scope.dockApps)
                  Expanded(
                    child: Center(
                      child: _IconButtonTile(
                        app: app,
                        size: 52 * scope.settings.iconScale,
                        onTap: () => scope.launchApp(app.packageName),
                        onLongPress: () => scope.openAppActions(app),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class LauncherSettings {
  const LauncherSettings({
    required this.mode,
    required this.wallpaper,
    required this.homeColumns,
    required this.drawerColumns,
    required this.iconScale,
    required this.labelScale,
    required this.showLabels,
    required this.compactDrawer,
  });

  final LauncherMode mode;
  final WallpaperStyle wallpaper;
  final int homeColumns;
  final int drawerColumns;
  final double iconScale;
  final double labelScale;
  final bool showLabels;
  final bool compactDrawer;

  factory LauncherSettings.defaults() {
    return const LauncherSettings(
      mode: LauncherMode.nebula,
      wallpaper: WallpaperStyle.system,
      homeColumns: 4,
      drawerColumns: 5,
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
    final wallpaperName = prefs.getString(_PrefsKeys.wallpaperStyle);
    final wallpaper =
        WallpaperStyle.values
            .where((style) => style.name == wallpaperName)
            .firstOrNull;

    return LauncherSettings(
      mode: mode ?? LauncherMode.nebula,
      wallpaper: wallpaper ?? WallpaperStyle.system,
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
    WallpaperStyle? wallpaper,
    int? homeColumns,
    int? drawerColumns,
    double? iconScale,
    double? labelScale,
    bool? showLabels,
    bool? compactDrawer,
  }) {
    return LauncherSettings(
      mode: mode ?? this.mode,
      wallpaper: wallpaper ?? this.wallpaper,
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
  static const wallpaperStyle = 'launcher_wallpaper_style';
  static const homeColumns = 'launcher_home_columns';
  static const drawerColumns = 'launcher_drawer_columns';
  static const iconScale = 'launcher_icon_scale';
  static const labelScale = 'launcher_label_scale';
  static const showLabels = 'launcher_show_labels';
  static const compactDrawer = 'launcher_compact_drawer';
  static const customWallpaperKey = 'launcher_custom_wallpaper';
  static const homeWidgets = 'launcher_home_widgets';

  static String workspaceFor(LauncherMode mode) =>
      'launcher_workspace_${mode.name}';
}
