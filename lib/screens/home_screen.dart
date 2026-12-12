import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../providers/expense_provider.dart';
import '../services/excel_service.dart';
import '../services/file_service.dart';
import '../widgets/delete_confirmation_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/expense_tile.dart';
import '../widgets/import_preview_dialog.dart';
import '../widgets/total_card.dart';
import 'expense_form_screen.dart';
import 'settings_screen.dart';

enum _HomeMenuAction { exportExcel, importExcel }

/// Main screen: total spent, list of expenses and the add button.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const ExcelService _excelService = ExcelService();
  static const FileService _fileService = FileService();

  Future<void> _exportToExcel(BuildContext context) async {
    final provider = context.read<ExpenseProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final expenses = provider.expenses;

    try {
      final bytes = _excelService.buildWorkbook(expenses);
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final saved = await _fileService.saveFile(
        bytes: bytes,
        fileName: 'expenses_$stamp.xlsx',
        mimeType: ExcelService.mimeType,
      );
      if (!saved) return; // user cancelled
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            expenses.isEmpty
                ? 'Saved an empty template (headers only)'
                : 'Exported ${expenses.length} '
                    'expense${expenses.length == 1 ? '' : 's'} to Excel',
          ),
        ),
      );
    } on PlatformException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Export failed: ${e.message ?? e.code}')),
      );
    } on ImportException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Export failed. Please try again.')),
      );
    }
  }

  Future<void> _importFromExcel(BuildContext context) async {
    final provider = context.read<ExpenseProvider>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      final bytes = await _fileService.pickFile();
      if (bytes == null) return; // user cancelled

      final parsed = _excelService.parseWorkbook(bytes);
      if (!context.mounted) return;

      final confirmed = await showImportPreviewDialog(context, parsed);
      if (!confirmed) return;

      final outcome = await provider.importExpenses(parsed.expenses);
      if (outcome == null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              provider.errorMessage ?? 'Import failed. Nothing was changed.',
            ),
          ),
        );
        return;
      }

      final parts = <String>[
        'Imported ${outcome.added} expense${outcome.added == 1 ? '' : 's'}',
        if (outcome.duplicates > 0)
          '${outcome.duplicates} duplicate${outcome.duplicates == 1 ? '' : 's'} skipped',
      ];
      messenger.showSnackBar(SnackBar(content: Text(parts.join(' • '))));
    } on ImportException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on PlatformException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Import failed: ${e.message ?? e.code}')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Import failed. Please try again.')),
      );
    }
  }

  void _openForm(BuildContext context, {Expense? expense}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExpenseFormScreen(expense: expense),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Expense expense) async {
    final provider = context.read<ExpenseProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDeleteConfirmationDialog(context, expense);
    if (!confirmed) return;

    final id = expense.id;
    if (id == null) return;
    final success = await provider.deleteExpense(id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Expense deleted'
              : (provider.errorMessage ?? 'Could not delete the expense.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpenseProvider>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final expenses = provider.expenses;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add expense'),
        tooltip: 'Add expense',
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => context.read<ExpenseProvider>().loadExpenses(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverAppBar(
                pinned: true,
                title: const Text('Expense Tracker'),
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                actions: [
                  IconButton(
                    tooltip: 'Settings',
                    icon: const Icon(Icons.settings_rounded),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                  ),
                  PopupMenuButton<_HomeMenuAction>(
                    tooltip: 'Excel import / export',
                    icon: const Icon(Icons.table_chart_rounded),
                    onSelected: (action) {
                      switch (action) {
                        case _HomeMenuAction.exportExcel:
                          _exportToExcel(context);
                        case _HomeMenuAction.importExcel:
                          _importFromExcel(context);
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _HomeMenuAction.exportExcel,
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.file_download_rounded),
                          title: Text('Export to Excel'),
                        ),
                      ),
                      PopupMenuItem(
                        value: _HomeMenuAction.importExcel,
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.file_upload_rounded),
                          title: Text('Import from Excel'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                sliver: SliverToBoxAdapter(
                  child: TotalCard(
                    total: provider.totalSpent,
                    count: expenses.length,
                  ),
                ),
              ),
              if (provider.errorMessage != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Material(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        leading: Icon(
                          Icons.error_outline_rounded,
                          color: scheme.onErrorContainer,
                        ),
                        title: Text(
                          provider.errorMessage!,
                          style: TextStyle(color: scheme.onErrorContainer),
                        ),
                        trailing: TextButton(
                          onPressed: () =>
                              context.read<ExpenseProvider>().loadExpenses(),
                          child: const Text('Retry'),
                        ),
                      ),
                    ),
                  ),
                ),
              if (provider.isLoading && expenses.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (expenses.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: EmptyState()),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'Recent expenses',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final expense = expenses[index];
                        return ExpenseTile(
                          key: ValueKey(expense.id),
                          expense: expense,
                          onTap: () => _openForm(context, expense: expense),
                          onEdit: () => _openForm(context, expense: expense),
                          onDelete: () => _confirmDelete(context, expense),
                        );
                      },
                      childCount: expenses.length,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
