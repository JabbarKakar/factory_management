import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/payment_repository.dart';
import '../../../domain/entities/customer.dart';
import '../../../domain/enums/invoice_enums.dart';
import '../dialogs/app_bottom_sheet.dart';
import '../forms/app_form_fields.dart';

class RecordOpeningBalancePaymentDialog extends StatefulWidget {
  const RecordOpeningBalancePaymentDialog({
    required this.customer,
    required this.remaining,
    super.key,
  });

  final Customer customer;
  final double remaining;

  static Future<bool?> show(
    BuildContext context, {
    required Customer customer,
    required double remaining,
  }) {
    return AppBottomSheet.show<bool>(
      context,
      isScrollControlled: true,
      child: RecordOpeningBalancePaymentDialog(
        customer: customer,
        remaining: remaining,
      ),
    );
  }

  @override
  State<RecordOpeningBalancePaymentDialog> createState() =>
      _RecordOpeningBalancePaymentDialogState();
}

class _RecordOpeningBalancePaymentDialogState
    extends State<RecordOpeningBalancePaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _paymentDate = DateTime.now();
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.remaining > 0
          ? ThousandsTextInputFormatter.format(widget.remaining)
          : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _paymentDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final amount =
        ThousandsTextInputFormatter.tryParseDouble(_amountController.text) ?? 0;
    if (amount <= 0) return;
    if (amount > widget.remaining + 0.005) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(AppStrings.openingBalancePaymentExceedsRemaining),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await getIt<PaymentRepository>().recordOpeningBalancePayment(
        customerId: widget.customer.id,
        amount: amount,
        method: _paymentMethod,
        paymentDate: _paymentDate,
        reference: _referenceController.text.trim().isEmpty
            ? null
            : _referenceController.text.trim(),
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(AppStrings.paymentRecorded),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e
                .toString()
                .replaceFirst('Exception: ', '')
                .replaceFirst('Bad state: ', ''),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: AppBottomSheet(
        title: AppStrings.payOpeningBalance,
        icon: Icons.account_balance_wallet_outlined,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.customer.name,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${AppStrings.openingBalanceRemaining}: ${Formatters.currencyPkr(widget.remaining)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsTextInputFormatter()],
                  style: AppFormFields.valueStyle(context),
                  decoration: AppFormFields.decoration(
                    context,
                    label: AppStrings.wagePaymentAmount,
                  ),
                  validator: (value) {
                    final amount =
                        ThousandsTextInputFormatter.tryParseDouble(
                          value ?? '',
                        ) ??
                        0;
                    if (amount <= 0) return AppStrings.amountMustBePositive;
                    if (amount > widget.remaining + 0.005) {
                      return AppStrings.openingBalancePaymentExceedsRemaining;
                    }
                    return null;
                  },
                ),
                AppFormFields.gap,
                DropdownButtonFormField<PaymentMethod>(
                  initialValue: _paymentMethod,
                  style: AppFormFields.valueStyle(context),
                  decoration: AppFormFields.decoration(
                    context,
                    label: AppStrings.paymentMethod,
                  ),
                  items: PaymentMethod.values
                      .map(
                        (method) => DropdownMenuItem(
                          value: method,
                          child: Text(
                            method.label,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _isSubmitting
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _paymentMethod = value);
                          }
                        },
                ),
                AppFormFields.gap,
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    AppStrings.wagePaymentDate,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  subtitle: Text(DateFormat.yMMMd().format(_paymentDate)),
                  trailing: const Icon(Icons.calendar_today_outlined, size: 18),
                  onTap: _isSubmitting ? null : _pickDate,
                ),
                AppFormFields.gap,
                TextFormField(
                  controller: _referenceController,
                  style: AppFormFields.valueStyle(context),
                  decoration: AppFormFields.decoration(
                    context,
                    label: AppStrings.reference,
                  ),
                ),
                AppFormFields.gap,
                TextFormField(
                  controller: _notesController,
                  style: AppFormFields.valueStyle(context),
                  decoration: AppFormFields.decoration(
                    context,
                    label: AppStrings.notes,
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text(AppStrings.recordPayment),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
