
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'providers/expense_provider.dart';
import 'screens/expense_form_screen.dart';
import 'screens/home_screen.dart';
import 'services/widget_service.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize SQLite specifically for Windows.
  if (defaultTargetPlatform == TargetPlatform.windows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => ExpenseProvider()..loadExpenses(),
      child: const ExpenseTrackerApp(),
    ),
  );
}

class ExpenseTrackerApp extends StatefulWidget {
  const ExpenseTrackerApp({super.key});

  @override
  State<ExpenseTrackerApp> createState() => _ExpenseTrackerAppState();
}

class _ExpenseTrackerAppState extends State<ExpenseTrackerApp> {
  final GlobalKey<NavigatorState> _navigatorKey =
  GlobalKey<NavigatorState>();

  bool _addFormOpen = false;

  @override
  void initState() {
    super.initState();

    final widgetService = WidgetService.instance;

    // Handle widget action while app is running.
    widgetService.setActionHandler(_handleWidgetAction);

    // Handle app launched from widget.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final action = await widgetService.consumeInitialAction();

      if (action != null) {
        _handleWidgetAction(action);
      }
    });
  }

  void _handleWidgetAction(LaunchAction launch) {
    final navigator = _navigatorKey.currentState;

    if (navigator == null) return;

    if (launch.action == WidgetService.actionAddExpense) {
      // Widget "+" button.
      if (_addFormOpen) return;
      _addFormOpen = true;

      navigator
          .push(
        MaterialPageRoute<void>(
          builder: (_) => const ExpenseFormScreen(),
        ),
      )
          .whenComplete(() {
        _addFormOpen = false;
      });
    } else if (launch.action == WidgetService.actionAddFromSms) {
      // "Add this expense?" SMS notification: only the amount is known.
      final amount = launch.amount;
      if (amount == null || amount <= 0) return;

      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ExpenseFormScreen(prefilledAmount: amount),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}
