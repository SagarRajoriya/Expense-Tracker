import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/expense_category.dart';
import '../models/payment_method.dart';
import '../providers/expense_provider.dart';
import '../utils/formatters.dart';

/// Form used for both adding a new expense and editing an existing one.
/// Pass [expense] to edit; leave null to add.
///
/// Pass [prefilledAmount] when opened from an SMS notification: only the
/// amount is filled in and the user must choose everything else (title,
/// category, payment method), so category and payment start unselected.
class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({super.key, this.expense, this.prefilledAmount});

  final Expense? expense;
  final double? prefilledAmount;

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  ExpenseCategory? _category;
  PaymentMethod? _paymentMethod;
  late DateTime _date;
  bool _saving = false;
  bool _showSelectionErrors = false;

  bool get _isEditing => widget.expense != null;

  /// True when opened from an SMS notification (amount known, rest asked).
  bool get _fromSms => !_isEditing && widget.prefilledAmount != null;

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    final now = DateTime.now();
    _titleController = TextEditingController(text: e?.title ?? '');
    _amountController = TextEditingController(
      text: e != null
          ? _formatAmountForEditing(e.amount)
          : (widget.prefilledAmount != null
              ? _formatAmountForEditing(widget.prefilledAmount!)
              : ''),
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
    _category = e?.category ?? (_fromSms ? null : ExpenseCategory.food);
    _paymentMethod = e?.paymentMethod ?? (_fromSms ? null : PaymentMethod.cash);
    _date = e?.date ?? DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  static String _formatAmountForEditing(double amount) {
    return amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final lastDate = DateTime(now.year + 1, now.month, now.day);
    final initial = _date.isAfter(lastDate) ? lastDate : _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: lastDate,
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final formOk = _formKey.currentState?.validate() ?? false;
    final category = _category;
    final paymentMethod = _paymentMethod;
    final selectionsOk = category != null && paymentMethod != null;
    if (!selectionsOk) setState(() => _showSelectionErrors = true);
    if (!formOk || category == null || paymentMethod == null) return;

    final provider = context.read<ExpenseProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final expense = Expense(
      id: widget.expense?.id,
      title: _titleController.text.trim(),
      amount: double.parse(_amountController.text.trim()),
      category: category,
      date: _date,
      paymentMethod: paymentMethod,
      notes: _notesController.text.trim(),
    );

    setState(() => _saving = true);
    final success = _isEditing
        ? await provider.updateExpense(expense)
        : await provider.addExpense(expense);
    if (!mounted) return;
    setState(() => _saving = false);

    if (success) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Expense updated' : 'Expense added'),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            provider.errorMessage ?? 'Could not save the expense.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit expense' : 'Add expense'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              if (_fromSms) ...[
                _SmsBanner(amount: widget.prefilledAmount!),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _titleController,
                autofocus: _fromSms,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Expense title',
                  hintText: 'e.g. Lunch with friends',
                  prefixIcon: Icon(Icons.title_rounded),
                  counterText: '',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  hintText: '0.00',
                  prefixIcon: Icon(Icons.currency_rupee_rounded),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return 'Please enter an amount';
                  final amount = double.tryParse(text);
                  if (amount == null) return 'Enter a valid number';
                  if (amount <= 0) return 'Amount must be greater than 0';
                  if (amount > 999999999) return 'Amount is too large';
                  return null;
                },
              ),
              const SizedBox(height: 24),
              Text('Category', style: textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in ExpenseCategory.values)
                    ChoiceChip(
                      avatar: Icon(
                        c.icon,
                        size: 18,
                        color: c.color,
                      ),
                      label: Text(c.label),
                      showCheckmark: false,
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                ],
              ),
              if (_showSelectionErrors && _category == null)
                const _SelectionError('Please choose a category'),
              const SizedBox(height: 24),
              Text('Date', style: textTheme.titleSmall),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.calendar_today_rounded),
                    suffixIcon: Icon(Icons.arrow_drop_down_rounded),
                  ),
                  child: Text(
                    Formatters.date(_date),
                    style: textTheme.bodyLarge,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text('Payment method', style: textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in PaymentMethod.values)
                    ChoiceChip(
                      avatar: Icon(m.icon, size: 18),
                      label: Text(m.label),
                      showCheckmark: false,
                      selected: _paymentMethod == m,
                      onSelected: (_) => setState(() => _paymentMethod = m),
                    ),
                ],
              ),
              if (_showSelectionErrors && _paymentMethod == null)
                const _SelectionError('Please choose a payment method'),
              const SizedBox(height: 24),
              TextFormField(
                controller: _notesController,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  alignLabelWithHint: true,
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 44),
                    child: Icon(Icons.notes_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_isEditing ? 'Save changes' : 'Save expense'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Explains that the amount came from an SMS.
class _SmsBanner extends StatelessWidget {
  const _SmsBanner({required this.amount});

  final double amount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.sms_rounded, color: scheme.onPrimaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${Formatters.currency(amount)} was taken from your SMS. '
              'Add the details below.',
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Red helper text shown under a chip group that still needs a choice.
class _SelectionError extends StatelessWidget {
  const _SelectionError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 4),
      child: Text(
        message,
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontSize: 12,
        ),
      ),
    );
  }
}
