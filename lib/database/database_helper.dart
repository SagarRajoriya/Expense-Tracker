import 'package:sqflite/sqflite.dart';

import '../models/expense.dart';

/// Thin SQLite data-access layer for expenses.
class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'expense_tracker.db';
  static const int _dbVersion = 1;
  static const String table = 'expenses';

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      '$dir/$_dbName',
      version: _dbVersion,
      onCreate: _onCreate,
    );
    _db = db;
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $table (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        date INTEGER NOT NULL,
        payment_method TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('CREATE INDEX idx_expenses_date ON $table (date DESC)');
  }

  /// Returns all expenses, newest first.
  Future<List<Expense>> getAllExpenses() async {
    final db = await database;
    final rows = await db.query(table, orderBy: 'date DESC, id DESC');
    return rows.map(Expense.fromMap).toList();
  }

  /// Inserts [expense] and returns the generated row id.
  Future<int> insertExpense(Expense expense) async {
    final db = await database;
    return db.insert(table, expense.toMap());
  }

  /// Inserts many expenses atomically (all or nothing).
  Future<void> insertAll(List<Expense> expenses) async {
    if (expenses.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final expense in expenses) {
        batch.insert(table, expense.toMap());
      }
      await batch.commit(noResult: true);
    });
  }

  Future<int> updateExpense(Expense expense) async {
    final id = expense.id;
    if (id == null) {
      throw ArgumentError('Cannot update an expense without an id.');
    }
    final db = await database;
    return db.update(table, expense.toMap(), where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteExpense(int id) async {
    final db = await database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }
}
