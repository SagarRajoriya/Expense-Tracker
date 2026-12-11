import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:intl/intl.dart';

import '../models/expense.dart';
import '../models/expense_category.dart';
import '../models/payment_method.dart';

/// A problem found in one row of an imported workbook.
class ImportRowError {
  const ImportRowError(this.rowNumber, this.message);

  /// 1-based row number as shown in Excel.
  final int rowNumber;
  final String message;

  @override
  String toString() => 'Row $rowNumber: $message';
}

/// Result of parsing a workbook: valid expenses plus per-row problems.
class ImportParseResult {
  const ImportParseResult({required this.expenses, required this.errors});

  final List<Expense> expenses;
  final List<ImportRowError> errors;
}

/// Thrown when the file as a whole can't be imported (not an Excel file,
/// missing columns, ...).
class ImportException implements Exception {
  const ImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Builds and parses `.xlsx` workbooks for exporting / importing expenses.
///
/// Sheet layout (row 1 = headers):
/// Title | Amount | Category | Date | Payment Method | Notes
class ExcelService {
  const ExcelService();

  static const String sheetName = 'Expenses';
  static const String mimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static const String _colTitle = 'Title';
  static const String _colAmount = 'Amount';
  static const String _colCategory = 'Category';
  static const String _colDate = 'Date';
  static const String _colPayment = 'Payment Method';
  static const String _colNotes = 'Notes';

  static const List<String> headers = [
    _colTitle,
    _colAmount,
    _colCategory,
    _colDate,
    _colPayment,
    _colNotes,
  ];

  // ---------------------------------------------------------------- export

  /// Creates an .xlsx file containing [expenses] (oldest first order is not
  /// enforced; rows follow the order given).
  Uint8List buildWorkbook(List<Expense> expenses) {
    final excel = xl.Excel.createExcel();
    final defaultName = excel.getDefaultSheet();
    if (defaultName != null && defaultName != sheetName) {
      excel.rename(defaultName, sheetName);
    }
    final sheet = excel[sheetName];

    sheet.appendRow(<xl.CellValue?>[
      for (final h in headers) xl.TextCellValue(h),
    ]);

    final headerStyle = xl.CellStyle(bold: true);
    for (var col = 0; col < headers.length; col++) {
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0))
          .cellStyle = headerStyle;
    }

    for (final e in expenses) {
      sheet.appendRow(<xl.CellValue?>[
        xl.TextCellValue(e.title),
        xl.DoubleCellValue(e.amount),
        xl.TextCellValue(e.category.label),
        xl.DateCellValue.fromDateTime(e.date),
        xl.TextCellValue(e.paymentMethod.label),
        xl.TextCellValue(e.notes),
      ]);
    }

    const widths = <double>[28, 14, 18, 14, 18, 40];
    for (var col = 0; col < widths.length; col++) {
      sheet.setColumnWidth(col, widths[col]);
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw const ImportException('Could not create the Excel file.');
    }
    return Uint8List.fromList(bytes);
  }

  // ---------------------------------------------------------------- import

  /// Parses an .xlsx file previously exported by this app (or any sheet with
  /// the same column headers). Never touches the database.
  ImportParseResult parseWorkbook(Uint8List bytes) {
    final xl.Excel excel;
    try {
      excel = xl.Excel.decodeBytes(bytes);
    } catch (_) {
      throw const ImportException(
        'This file could not be read. Please choose a valid .xlsx file.',
      );
    }

    xl.Sheet? sheet = excel.tables[sheetName];
    if (sheet == null) {
      for (final candidate in excel.tables.values) {
        if (candidate.maxRows > 0) {
          sheet = candidate;
          break;
        }
      }
    }
    if (sheet == null || sheet.maxRows == 0) {
      throw const ImportException('The spreadsheet is empty.');
    }

    final rows = sheet.rows;
    final columns = _mapHeaders(rows.first);
    final missing = [
      if (!columns.containsKey(_colTitle)) _colTitle,
      if (!columns.containsKey(_colAmount)) _colAmount,
      if (!columns.containsKey(_colDate)) _colDate,
    ];
    if (missing.isNotEmpty) {
      throw ImportException(
        'Missing required column(s): ${missing.join(', ')}. '
        'The first row must contain the headers: ${headers.join(', ')}.',
      );
    }

    final expenses = <Expense>[];
    final errors = <ImportRowError>[];

    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      final rowNumber = i + 1;

      if (_isBlankRow(row)) continue;

      final title = _text(_cell(row, columns[_colTitle]));
      if (title.isEmpty) {
        errors.add(ImportRowError(rowNumber, 'Title is empty'));
        continue;
      }

      final amount = _parseAmount(_cell(row, columns[_colAmount]));
      if (amount == null) {
        errors.add(ImportRowError(rowNumber, 'Amount is missing or invalid'));
        continue;
      }
      if (amount <= 0 || amount > 999999999) {
        errors.add(
          ImportRowError(rowNumber, 'Amount must be greater than 0'),
        );
        continue;
      }

      final date = _parseDate(_cell(row, columns[_colDate]));
      if (date == null) {
        errors.add(ImportRowError(rowNumber, 'Date is missing or invalid'));
        continue;
      }

      expenses.add(
        Expense(
          title: title.length > 60 ? title.substring(0, 60) : title,
          amount: double.parse(amount.toStringAsFixed(2)),
          category: _parseCategory(_text(_cell(row, columns[_colCategory]))),
          date: date,
          paymentMethod:
              _parsePayment(_text(_cell(row, columns[_colPayment]))),
          notes: _text(_cell(row, columns[_colNotes])),
        ),
      );
    }

    return ImportParseResult(expenses: expenses, errors: errors);
  }

  // --------------------------------------------------------------- helpers

  /// Maps normalised header name -> column index.
  Map<String, int> _mapHeaders(List<xl.Data?> headerRow) {
    const aliases = <String, String>{
      'title': _colTitle,
      'expense title': _colTitle,
      'name': _colTitle,
      'amount': _colAmount,
      'category': _colCategory,
      'date': _colDate,
      'payment method': _colPayment,
      'payment': _colPayment,
      'payment mode': _colPayment,
      'notes': _colNotes,
      'note': _colNotes,
    };
    final result = <String, int>{};
    for (var i = 0; i < headerRow.length; i++) {
      final raw = headerRow[i]?.value?.toString().trim().toLowerCase();
      if (raw == null || raw.isEmpty) continue;
      final canonical = aliases[raw];
      if (canonical != null && !result.containsKey(canonical)) {
        result[canonical] = i;
      }
    }
    return result;
  }

  xl.CellValue? _cell(List<xl.Data?> row, int? index) {
    if (index == null || index >= row.length) return null;
    return row[index]?.value;
  }

  bool _isBlankRow(List<xl.Data?> row) {
    for (final cell in row) {
      final v = cell?.value;
      if (v != null && v.toString().trim().isNotEmpty) return false;
    }
    return true;
  }

  String _text(xl.CellValue? value) {
    if (value == null) return '';
    return value.toString().trim();
  }

  double? _parseAmount(xl.CellValue? value) {
    if (value == null) return null;
    if (value is xl.IntCellValue) return value.value.toDouble();
    if (value is xl.DoubleCellValue) return value.value;
    if (value is xl.TextCellValue) {
      final cleaned = value.value.toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
      if (cleaned.isEmpty) return null;
      return double.tryParse(cleaned);
    }
    return null;
  }

  static final List<DateFormat> _textDateFormats = [
    DateFormat('yyyy-MM-dd'),
    DateFormat('dd/MM/yyyy'),
    DateFormat('dd-MM-yyyy'),
    DateFormat('d MMM yyyy'),
    DateFormat('d MMMM yyyy'),
  ];

  DateTime? _parseDate(xl.CellValue? value) {
    if (value == null) return null;

    if (value is xl.DateCellValue) {
      return DateTime(value.year, value.month, value.day);
    }
    if (value is xl.DateTimeCellValue) {
      return DateTime(value.year, value.month, value.day);
    }
    // A plain number: treat as an Excel serial date.
    if (value is xl.IntCellValue || value is xl.DoubleCellValue) {
      final serial = value is xl.IntCellValue
          ? value.value.toDouble()
          : (value as xl.DoubleCellValue).value;
      if (serial < 1 || serial > 80000) return null;
      final d = DateTime(1899, 12, 30).add(Duration(days: serial.floor()));
      return DateTime(d.year, d.month, d.day);
    }
    if (value is xl.TextCellValue) {
      final text = value.value.toString().trim();
      if (text.isEmpty) return null;
      for (final format in _textDateFormats) {
        try {
          final parsed = format.parseStrict(text);
          return DateTime(parsed.year, parsed.month, parsed.day);
        } on FormatException {
          // try next format
        }
      }
      final iso = DateTime.tryParse(text);
      if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    }
    return null;
  }

  ExpenseCategory _parseCategory(String text) {
    final t = text.toLowerCase();
    for (final c in ExpenseCategory.values) {
      if (c.label.toLowerCase() == t || c.name == t) return c;
    }
    return ExpenseCategory.other;
  }

  PaymentMethod _parsePayment(String text) {
    final t = text.toLowerCase();
    for (final m in PaymentMethod.values) {
      if (m.label.toLowerCase() == t || m.name == t) return m;
    }
    return PaymentMethod.other;
  }
}
