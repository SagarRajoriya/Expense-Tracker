import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../utils/formatters.dart';

/// Asks the user to confirm deleting [expense]. Resolves to true if confirmed.
Future<bool> showDeleteConfirmationDialog(
  BuildContext context,
  Expense expense,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        icon: Icon(Icons.delete_outline_rounded, color: scheme.error, size: 32),
        title: const Text('Delete expense?'),
        content: Text(
          '"${expense.title}" (${Formatters.currency(expense.amount)}) will be '
          'permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
              minimumSize: const Size(96, 44),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
