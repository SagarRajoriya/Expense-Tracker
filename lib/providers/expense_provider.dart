import 'package:flutter/foundation.dart';

import '../database/database_helper.dart';
import '../models/expense.dart';
import '../services/widget_service.dart';
import '../utils/formatters.dart';

/// Outcome of importing expenses from a spreadsheet.
class ImportOutcome {
  const ImportOutcome({required this.added, required this.duplicates});

  final int added;
  final int duplicates;
}

/// Holds expense state, talks to SQLite and keeps the home screen widget in
/// sync after every change.
class ExpenseProvider extends ChangeNotifier {
  ExpenseProvider({DatabaseHelper? database, WidgetService? widgetService})
      : _db = database ?? DatabaseHelper.instance,
        _widgetService = widgetService ?? WidgetService.instance;

  final DatabaseHelper _db;
  final WidgetService _widgetService;

  List<Expense> _expenses = const [];
  bool _isLoading = true;
  String? _errorMessage;

  List<Expense> get expenses => _expenses;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  double get totalSpent =>
      _expenses.fold<double>(0, (sum, e) => sum + e.amount);

  /// Loads all expenses from the database.
  Future<void> loadExpenses() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _expenses = await _db.getAllExpenses();
    } catch (e) {
      _errorMessage = 'Could not load expenses. Please try again.';
      debugPrint('loadExpenses error: $e');
    }
    _isLoading = false;
    notifyListeners();
    await _syncWidget();
  }

  /// Returns true on success.
  Future<bool> addExpense(Expense expense) async {
    return _mutate(() => _db.insertExpense(expense));
  }

  /// Imports [incoming] expenses in one transaction. Rows identical to an
  /// expense that already exists (same title, amount, category, date and
  /// payment method) are skipped, so re-importing a file is harmless.
  /// Returns null if saving failed.
  Future<ImportOutcome?> importExpenses(List<Expense> incoming) async {
    final remaining = <String, int>{};
    for (final e in _expenses) {
      remaining.update(_fingerprint(e), (n) => n + 1, ifAbsent: () => 1);
    }

    final toInsert = <Expense>[];
    var duplicates = 0;
    for (final e in incoming) {
      final key = _fingerprint(e);
      final count = remaining[key] ?? 0;
      if (count > 0) {
        remaining[key] = count - 1;
        duplicates++;
      } else {
        toInsert.add(e);
      }
    }

    final ok = await _mutate(() => _db.insertAll(toInsert));
    if (!ok) return null;
    return ImportOutcome(added: toInsert.length, duplicates: duplicates);
  }

  static String _fingerprint(Expense e) {
    final d = e.date;
    return '${e.title.trim().toLowerCase()}|${e.amount.toStringAsFixed(2)}|'
        '${d.year}-${d.month}-${d.day}|${e.category.name}|'
        '${e.paymentMethod.name}';
  }

  Future<bool> updateExpense(Expense expense) async {
    return _mutate(() => _db.updateExpense(expense));
  }

  Future<bool> deleteExpense(int id) async {
    return _mutate(() => _db.deleteExpense(id));
  }

  Future<bool> _mutate(Future<Object?> Function() action) async {
    try {
      await action();
      _expenses = await _db.getAllExpenses();
      _errorMessage = null;
      notifyListeners();
      await _syncWidget();
      return true;
    } catch (e) {
      debugPrint('Expense mutation error: $e');
      _errorMessage = 'Something went wrong while saving. Please try again.';
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _syncWidget() {
    return _widgetService.updateWidget(
      formattedTotal: Formatters.currency(totalSpent),
      expenseCount: _expenses.length,
    );
  }
}
