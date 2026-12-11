import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A captured SMS handed over by the Android module. Kept in memory only
/// long enough to parse it; never logged or persisted by Dart.
class RawSms {
  const RawSms({required this.sender, required this.body, required this.receivedAtMillis});

  final String sender;
  final String body;
  final int receivedAtMillis;

  DateTime get receivedAt => DateTime.fromMillisecondsSinceEpoch(receivedAtMillis);
}

/// Dart side of the `hisab/sms` MethodChannel (Android only).
class SmsChannel {
  SmsChannel([MethodChannel? channel]) : _channel = channel ?? const MethodChannel('hisab/sms');

  final MethodChannel _channel;

  /// SMS capture exists only on Android.
  static bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> hasPermission() async {
    if (!isSupported) return false;
    return await _channel.invokeMethod<bool>('hasPermission') ?? false;
  }

  /// Asks for RECEIVE_SMS and READ_SMS. True when both were granted.
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    return await _channel.invokeMethod<bool>('requestPermission') ?? false;
  }

  /// Calls [callback] whenever Android queues a new SMS or notification
  /// while the app is running.
  void onQueued(void Function() callback) {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'queued') callback();
    });
  }

  /// Notification access for the payment-notification reader.
  Future<bool> hasNotificationAccess() async {
    if (!isSupported) return false;
    return await _channel.invokeMethod<bool>('hasNotificationAccess') ?? false;
  }

  /// Opens Android's "Notification access" settings page.
  Future<void> openNotificationAccess() async {
    if (!isSupported) return;
    await _channel.invokeMethod<bool>('openNotificationAccess');
  }

  /// Returns and deletes every queued message (SMS and notifications).
  Future<List<RawSms>> drainQueue() async {
    if (!isSupported) return const [];
    final raw = await _channel.invokeListMethod<Object?>('drainQueue') ?? const [];
    return [
      for (final item in raw)
        if (item is Map)
          RawSms(
            sender: item['sender'] as String? ?? '',
            body: item['body'] as String? ?? '',
            receivedAtMillis: (item['receivedAtMillis'] as num?)?.toInt() ?? 0,
          ),
    ];
  }

  /// Reads the inbox from [from] onwards with the same filters as the live
  /// receiver and adds matches to the queue. Returns how many were queued.
  Future<int> backfill(DateTime from) async {
    if (!isSupported) return 0;
    return await _channel.invokeMethod<int>('backfill', {
          'fromMillis': from.millisecondsSinceEpoch,
        }) ??
        0;
  }
}
