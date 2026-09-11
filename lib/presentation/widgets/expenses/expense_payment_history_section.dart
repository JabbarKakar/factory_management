import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/expense.dart';
import '../../../domain/entities/expense_payment.dart';
import '../tile_options_menu.dart';
import '../job_work/job_work_detail_section.dart';

class ExpensePaymentHistorySection extends StatelessWidget {
  const ExpensePaymentHistorySection({
    required this.expense,
    required this.payments,
    this.paymentsError,
    this.canCorrect = false,
    this.canRecord = false,
    this.onRecord,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  final Expense expense;
  final List<ExpensePayment> payments;
  final String? paymentsError;
  final bool canCorrect;
  final bool canRecord;
  final VoidCallback? onRecord;
  final ValueChanged<ExpensePayment>? onEdit;
  final ValueChanged<ExpensePayment>? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final totalPaid = payments.fold<double>(
      0,
      (sum, payment) => sum + payment.amount,
    );
    final showLegacyPaidNote =
        payments.isEmpty && expense.paidAmount > 0.005 && paymentsError == null;

    return JobWorkDetailSection(
      title: AppStrings.paymentHistory,
      icon: Icons.payments_outlined,
      action: canRecord && onRecord != null
          ? FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: onRecord,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.payments_outlined, size: 14),
                  SizedBox(width: 4),
                  Text(AppStrings.recordPayment),
                ],
              ),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: paymentsError != null
            ? Text(
                paymentsError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  height: 1.35,
                  color: theme.colorScheme.error,
                ),
              )
            : payments.isEmpty
                ? Text(
                    showLegacyPaidNote
                        ? AppStrings.expenseLegacyPaidWithoutPayments
                        : AppStrings.noPaymentsYet,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      height: 1.35,
                      color: muted,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.amountPaid,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: muted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  Formatters.currencyPkr(totalPaid),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: AppColors.success,
                                    height: 1.15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${payments.length} ${AppStrings.paymentsRecorded}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: muted,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < payments.length; i++) ...[
                        _ExpensePaymentRow(
                          payment: payments[i],
                          canCorrect: canCorrect &&
                              !payments[i].isPostedFromWorkerWage,
                          onEdit: onEdit,
                          onDelete: onDelete,
                        ),
                        if (i < payments.length - 1) const SizedBox(height: 8),
                      ],
                    ],
                  ),
      ),
    );
  }
}

class _ExpensePaymentRow extends StatelessWidget {
  const _ExpensePaymentRow({
    required this.payment,
    required this.canCorrect,
    this.onEdit,
    this.onDelete,
  });

  final ExpensePayment payment;
  final bool canCorrect;
  final ValueChanged<ExpensePayment>? onEdit;
  final ValueChanged<ExpensePayment>? onDelete;

  List<TileMenuAction> _menuActions() {
    final actions = <TileMenuAction>[];

    if (onEdit != null) {
      actions.add(
        TileMenuAction(
          label: AppStrings.editPayment,
          icon: Icons.edit_outlined,
          onSelected: () => onEdit!(payment),
        ),
      );
    }

    if (onDelete != null) {
      actions.add(
        TileMenuAction(
          label: AppStrings.deletePayment,
          icon: Icons.delete_outline_rounded,
          onSelected: () => onDelete!(payment),
          destructive: true,
        ),
      );
    }

    return actions;
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final dateLabel = DateFormat.yMMMd().format(payment.paymentDate);
    final menuActions = canCorrect ? _menuActions() : const <TileMenuAction>[];
    final subtitle = [
      if (payment.isPostedFromWorkerWage)
        AppStrings.workerWagePaymentLockedNote,
      if (payment.reference != null && payment.reference!.trim().isNotEmpty)
        payment.reference!,
      if (payment.notes != null && payment.notes!.trim().isNotEmpty)
        payment.notes!,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            payment.isPostedFromWorkerWage
                ? Icons.groups_outlined
                : Icons.check_circle_outline,
            size: 16,
            color: AppColors.success,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$dateLabel · ${payment.method.label}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        height: 1.25,
                      ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: muted,
                          fontSize: 10,
                          height: 1.2,
                        ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            Formatters.currencyPkr(payment.amount),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: AppColors.success,
                ),
          ),
          if (menuActions.isNotEmpty) TileOptionsButton(actions: menuActions),
        ],
      ),
    );
  }
}
