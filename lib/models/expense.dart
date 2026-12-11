import 'expense_category.dart';
import 'payment_method.dart';

/// Immutable expense entity persisted in SQLite.
class Expense {
  const Expense({
    this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.date,
    required this.paymentMethod,
    this.notes = '',
  });

  final int? id;
  final String title;
  final double amount;
  final ExpenseCategory category;
  final DateTime date;
  final PaymentMethod paymentMethod;
  final String notes;

  Expense copyWith({
    int? id,
    String? title,
    double? amount,
    ExpenseCategory? category,
    DateTime? date,
    PaymentMethod? paymentMethod,
    String? notes,
  }) {
    return Expense(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      date: date ?? this.date,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      notes: notes ?? this.notes,
    );
  }

  /// Map used for inserting/updating rows. `id` is omitted when null so that
  /// SQLite can auto-generate it.
  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'amount': amount,
      'category': category.name,
      'date': date.millisecondsSinceEpoch,
      'payment_method': paymentMethod.name,
      'notes': notes,
    };
  }

  factory Expense.fromMap(Map<String, Object?> map) {
    return Expense(
      id: map['id'] as int?,
      title: (map['title'] as String?) ?? '',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      category: ExpenseCategory.fromName(map['category'] as String?),
      date: DateTime.fromMillisecondsSinceEpoch((map['date'] as int?) ?? 0),
      paymentMethod: PaymentMethod.fromName(map['payment_method'] as String?),
      notes: (map['notes'] as String?) ?? '',
    );
  }
}
