import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Current state of the "Detect expenses from SMS" feature.
class SmsStatus {
  const SmsStatus({
    required this.enabled,
    required this.smsGranted,
    required this.notificationsGranted,
  });

  static const SmsStatus off = SmsStatus(
    enabled: false,
    smsGranted: false,
    notificationsGranted: false,
  );

  /// Feature switched on AND both permissions are currently granted.
  final bool enabled;
  final bool smsGranted;
  final bool notificationsGranted;

  factory SmsStatus.fromMap(Map<String, dynamic>? map) {
    if (map == null) return off;
    return SmsStatus(
      enabled: map['enabled'] == true,
      smsGranted: map['smsGranted'] == true,
      notificationsGranted: map['notificationsGranted'] == true,
    );
  }
}

/// Talks to `MainActivity.kt` to switch SMS detection on/off. The SMS itself
/// is handled natively by `SmsReceiver.kt`, so it works with the app closed.
class SmsService {
  const SmsService();

  static const MethodChannel _channel =
      MethodChannel('com.example.expense_tracker/sms');

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<SmsStatus> getStatus() async {
    if (!isSupported) return SmsStatus.off;
    final map = await _channel.invokeMapMethod<String, dynamic>('getStatus');
    return SmsStatus.fromMap(map);
  }

  /// Asks for the SMS + notification permissions and switches detection on.
  /// Check [SmsStatus.enabled] on the result: it stays false if the user
  /// denied a permission.
  Future<SmsStatus> enable() async {
    if (!isSupported) return SmsStatus.off;
    final map = await _channel.invokeMapMethod<String, dynamic>('enable');
    return SmsStatus.fromMap(map);
  }

  Future<SmsStatus> disable() async {
    if (!isSupported) return SmsStatus.off;
    final map = await _channel.invokeMapMethod<String, dynamic>('disable');
    return SmsStatus.fromMap(map);
  }

  /// Posts a sample "Add this expense?" notification (₹250.00).
  Future<void> sendTestNotification() async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('sendTestNotification');
  }

  Future<void> openAppSettings() async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('openAppSettings');
  }
}
