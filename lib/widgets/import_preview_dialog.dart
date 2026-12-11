import 'package:flutter/material.dart';

import '../services/excel_service.dart';

/// Shows what was found in the chosen file and asks whether to import it.
/// Resolves to true if the user confirms.
Future<bool> showImportPreviewDialog(
  BuildContext context,
  ImportParseResult result,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      final textTheme = Theme.of(dialogContext).textTheme;
      final count = result.expenses.length;
      final errors = result.errors;
      const maxShown = 5;

      return AlertDialog(
        icon: Icon(Icons.upload_file_rounded, color: scheme.primary, size: 32),
        title: const Text('Import expenses'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count == 0
                    ? 'No valid expenses were found in this file.'
                    : '$count expense${count == 1 ? '' : 's'} ready to import.',
                style: textTheme.bodyLarge,
              ),
              if (count > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Expenses that already exist in the app are skipped.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (errors.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  '${errors.length} row${errors.length == 1 ? '' : 's'} '
                  'will be skipped:',
                  style: textTheme.titleSmall?.copyWith(color: scheme.error),
                ),
                const SizedBox(height: 6),
                for (final error in errors.take(maxShown))
                  Text('• $error', style: textTheme.bodySmall),
                if (errors.length > maxShown)
                  Text(
                    '…and ${errors.length - maxShown} more',
                    style: textTheme.bodySmall,
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          if (count > 0)
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Import'),
            ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
