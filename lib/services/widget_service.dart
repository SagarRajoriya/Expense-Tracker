import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// An action the app was launched with: the widget "+" button, or an
/// "Add this expense?" SMS notification (which also carries an amount).
class LaunchAction {
  const LaunchAction(this.action, {this.amount});

  final String action;
  final double? amount;

  /// Parses the payload sent by `MainActivity.kt` ({action, amount}).
  static LaunchAction? fromArguments(Object? arguments) {
    if (arguments is String) return LaunchAction(arguments);
    if (arguments is Map) {
      final action = arguments['action'];
      if (action is! String) return null;
      final raw = arguments['amount'];
      double? amount;
      if (raw is num) {
        amount = raw.toDouble();
      } else if (raw is String) {
        amount = double.tryParse(raw);
      }
      return LaunchAction(action, amount: amount);
    }
    return null;
  }
}

/// Bridges Flutter and the native Android home screen widget.
///
/// Native side: `MainActivity.kt` (channel handler) and
/// `ExpenseWidgetProvider.kt` (the App Widget).
class WidgetService {
  WidgetService._();

  static final WidgetService instance = WidgetService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.expense_tracker/widget');

  /// Action sent by the widget's "+" button.
  static const String actionAddExpense = 'add_expense';

  /// Action sent by the "Add this expense?" SMS notification.
  static const String actionAddFromSms = 'add_expense_from_sms';

  bool get _supported => !kIsWeb && Platform.isAndroid;

  /// Pushes the latest total to the native widget and refreshes it.
  Future<void> updateWidget({
    required String formattedTotal,
    required int expenseCount,
  }) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('updateWidget', {
        'total': formattedTotal,
        'count': expenseCount,
      });
    } on PlatformException catch (e) {
      debugPrint('Widget update failed: ${e.message}');
    } on MissingPluginException {
      debugPrint('Widget channel not available.');
    }
  }

  /// Returns (and clears) the action that launched the app from the widget
  /// or a notification, or null if the app was opened normally.
  Future<LaunchAction?> consumeInitialAction() async {
    if (!_supported) return null;
    try {
      final raw = await _channel.invokeMethod<Object?>('getInitialAction');
      return LaunchAction.fromArguments(raw);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Registers a callback for actions that arrive while the app is already
  /// running (e.g. the widget "+" button or an SMS notification tapped while
  /// the app is in the background).
  void setActionHandler(void Function(LaunchAction action) onAction) {
    if (!_supported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction') {
        final launch = LaunchAction.fromArguments(call.arguments);
        if (launch != null) onAction(launch);
      }
      return null;
    });
  }
}
