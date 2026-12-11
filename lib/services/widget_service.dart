import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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

  /// Returns (and clears) the action that launched the app from the widget,
  /// or null if the app was opened normally.
  Future<String?> consumeInitialAction() async {
    if (!_supported) return null;
    try {
      return await _channel.invokeMethod<String>('getInitialAction');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Registers a callback for widget actions that arrive while the app is
  /// already running (e.g. the widget "+" button tapped in the background).
  void setActionHandler(void Function(String action) onAction) {
    if (!_supported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction') {
        final action = call.arguments as String?;
        if (action != null) onAction(action);
      }
      return null;
    });
  }
}
