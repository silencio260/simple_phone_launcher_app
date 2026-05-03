import 'dart:convert';

import 'package:flutter/services.dart';

class NotificationDataSource {
  static const _channel = MethodChannel('launcher/notifications');
  static const _eventChannel = EventChannel('launcher/notifications/events');

  Stream<Map<String, int>>? _stream;

  Stream<Map<String, int>> get badgeStream {
    _stream ??= _eventChannel
        .receiveBroadcastStream()
        .map((event) => _decode(event as String));
    return _stream!;
  }

  Future<Map<String, int>> getBadgeCounts() async {
    try {
      final json =
          await _channel.invokeMethod<String>('getBadgeCounts') ?? '{}';
      return _decode(json);
    } catch (_) {
      return {};
    }
  }

  Map<String, int> _decode(String json) {
    final raw = jsonDecode(json) as Map<String, dynamic>;
    return raw.map((k, v) => MapEntry(k, (v as num).toInt()));
  }
}
