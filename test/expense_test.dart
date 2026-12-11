import 'package:expense_tracker/models/expense.dart';
import 'package:expense_tracker/models/expense_category.dart';
import 'package:expense_tracker/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Expense survives a toMap/fromMap round trip', () {
    final original = Expense(
      id: 7,
      title: 'Coffee',
      amount: 149.5,
      category: ExpenseCategory.food,
      date: DateTime(2026, 1, 15),
      paymentMethod: PaymentMethod.upi,
      notes: 'Morning',
    );

    final copy = Expense.fromMap(original.toMap());

    expect(copy.id, 7);
    expect(copy.title, 'Coffee');
    expect(copy.amount, 149.5);
    expect(copy.category, ExpenseCategory.food);
    expect(copy.date, DateTime(2026, 1, 15));
    expect(copy.paymentMethod, PaymentMethod.upi);
    expect(copy.notes, 'Morning');
  });

  test('Unknown stored enum names fall back to Other', () {
    expect(ExpenseCategory.fromName('nope'), ExpenseCategory.other);
    expect(PaymentMethod.fromName(null), PaymentMethod.other);
  });
}
