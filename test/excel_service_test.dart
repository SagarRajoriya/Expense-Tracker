import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:expense_tracker/models/expense.dart';
import 'package:expense_tracker/models/expense_category.dart';
import 'package:expense_tracker/models/payment_method.dart';
import 'package:expense_tracker/services/excel_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = ExcelService();

  test('Export then import returns the same expenses', () {
    final original = [
      Expense(
        title: 'Lunch',
        amount: 250.5,
        category: ExpenseCategory.food,
        date: DateTime(2026, 3, 14),
        paymentMethod: PaymentMethod.upi,
        notes: 'With team',
      ),
      Expense(
        title: 'Metro card',
        amount: 500,
        category: ExpenseCategory.travel,
        date: DateTime(2026, 3, 15),
        paymentMethod: PaymentMethod.card,
      ),
    ];

    final result = service.parseWorkbook(service.buildWorkbook(original));

    expect(result.errors, isEmpty);
    expect(result.expenses, hasLength(2));
    final first = result.expenses[0];
    expect(first.title, 'Lunch');
    expect(first.amount, 250.5);
    expect(first.category, ExpenseCategory.food);
    expect(first.date, DateTime(2026, 3, 14));
    expect(first.paymentMethod, PaymentMethod.upi);
    expect(first.notes, 'With team');
    expect(result.expenses[1].category, ExpenseCategory.travel);
  });

  test('Empty export is a valid template with no rows', () {
    final result = service.parseWorkbook(service.buildWorkbook(const []));
    expect(result.expenses, isEmpty);
    expect(result.errors, isEmpty);
  });

  test('Bad rows are reported, good rows are kept, text dates are parsed', () {
    final excel = xl.Excel.createExcel();
    final sheet = excel['Sheet1'];
    sheet.appendRow(<xl.CellValue?>[
      xl.TextCellValue('Title'),
      xl.TextCellValue('Amount'),
      xl.TextCellValue('Category'),
      xl.TextCellValue('Date'),
      xl.TextCellValue('Payment Method'),
    ]);
    sheet.appendRow(<xl.CellValue?>[
      xl.TextCellValue('Good row'),
      xl.TextCellValue('₹1,200.00'),
      xl.TextCellValue('bills'),
      xl.TextCellValue('15/01/2026'),
      xl.TextCellValue('Cash'),
    ]);
    sheet.appendRow(<xl.CellValue?>[
      xl.TextCellValue(''),
      xl.IntCellValue(10),
      xl.TextCellValue('Food'),
      xl.TextCellValue('2026-01-01'),
    ]);
    sheet.appendRow(<xl.CellValue?>[
      xl.TextCellValue('Bad amount'),
      xl.TextCellValue('abc'),
      xl.TextCellValue('Food'),
      xl.TextCellValue('2026-01-01'),
    ]);

    final bytes = Uint8List.fromList(excel.encode()!);
    final result = service.parseWorkbook(bytes);

    expect(result.expenses, hasLength(1));
    expect(result.expenses.single.title, 'Good row');
    expect(result.expenses.single.amount, 1200);
    expect(result.expenses.single.category, ExpenseCategory.bills);
    expect(result.expenses.single.date, DateTime(2026, 1, 15));
    expect(result.errors.map((e) => e.rowNumber), [3, 4]);
  });

  test('Missing required columns throws ImportException', () {
    final excel = xl.Excel.createExcel();
    excel['Sheet1'].appendRow(<xl.CellValue?>[xl.TextCellValue('Foo')]);
    final bytes = Uint8List.fromList(excel.encode()!);

    expect(() => service.parseWorkbook(bytes), throwsA(isA<ImportException>()));
  });

  test('Garbage bytes throw ImportException', () {
    expect(
      () => service.parseWorkbook(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<ImportException>()),
    );
  });
}
