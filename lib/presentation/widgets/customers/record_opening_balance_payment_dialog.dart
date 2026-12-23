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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final outline = theme.colorScheme.outline.withValues(
      alpha: isDark ? 0.35 : 0.45,
    );

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: AppBottomSheet(
          title: AppStrings.payOpeningBalance,
          subtitle: widget.customer.name,
          icon: Icons.payments_outlined,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: outline),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppStrings.remaining,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          Formatters.currencyPkr(widget.remaining),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: widget.remaining > 0.005
                                ? theme.colorScheme.primary
                                : AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _amountController,
                    enabled: !_isSubmitting,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      ThousandsTextInputFormatter(
                        allowDecimal: true,
                        decimalDigits: 2,
                      ),
                    ],
                    style: AppFormFields.valueStyle(context),
                    decoration: AppFormFields.decoration(
                      context,
                      label: AppStrings.wagePaymentAmount,
                      hint:
                          '${AppStrings.remaining} ${Formatters.currencyPkr(widget.remaining)}',
                    ),
                    validator: (value) {
                      final amount =
                          ThousandsTextInputFormatter.tryParseDouble(
                            value ?? '',
                          ) ??
                          0;
                      if (amount <= 0) return AppStrings.amountMustBePositive;
                      if (amount > widget.remaining + 0.005) {
                        return AppStrings
                            .openingBalancePaymentExceedsRemaining;
                      }
                      return null;
                    },
                  ),
                  AppFormFields.gap,
                  Row(
                    children: [
                      Expanded(
                        child: AppFormDateField(
                          label: AppStrings.wagePaymentDate,
                          value: DateFormat.yMMMd().format(_paymentDate),
                          onTap: _isSubmitting ? null : _pickDate,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<PaymentMethod>(
                          key: ValueKey(_paymentMethod),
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
                      ),
                    ],
                  ),
                  AppFormFields.gap,
                  TextFormField(
                    controller: _referenceController,
                    enabled: !_isSubmitting,
                    style: AppFormFields.valueStyle(context),
                    decoration: AppFormFields.decoration(
                      context,
                      label: AppStrings.reference,
                    ),
                  ),
                  AppFormFields.gap,
                  TextFormField(
                    controller: _notesController,
                    enabled: !_isSubmitting,
                    style: AppFormFields.valueStyle(context),
                    decoration: AppFormFields.decoration(
                      context,
                      label: AppStrings.notes,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text(
                      AppStrings.recordPayment,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
