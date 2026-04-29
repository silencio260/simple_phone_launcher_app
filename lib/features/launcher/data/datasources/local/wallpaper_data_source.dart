import 'package:flutter/services.dart';

class WallpaperDataSource {
  static const _channel = MethodChannel('launcher/wallpaper');

  Uint8List? _cached;

  Future<Uint8List?> getWallpaper({bool forceRefresh = false}) async {
    if (_cached != null && !forceRefresh) return _cached;
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('getWallpaper');
      _cached = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  void clearCache() => _cached = null;
}
