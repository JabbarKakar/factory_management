import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/expense.dart';
import '../../../domain/enums/expense_enums.dart';

class ExpenseDetailHero extends StatelessWidget {
  const ExpenseDetailHero({required this.expense, super.key});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final outline =
        theme.colorScheme.outline.withValues(alpha: isDark ? 0.35 : 0.45);
    final accent = switch (expense.paymentStatus) {
      ExpensePaymentStatus.paid => AppColors.success,
      ExpensePaymentStatus.partiallyPaid => AppColors.warning,
      ExpensePaymentStatus.unpaid => theme.colorScheme.error,
    };
    const cardShape = BorderRadius.only(
      topRight: Radius.circular(14),
      bottomRight: Radius.circular(14),
    );
    final due = expense.effectiveDueAmount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: cardShape,
          border: Border.all(color: outline),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              expense.description.isEmpty
                                  ? expense.expenseNumber
                                  : expense.description,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                height: 1.2,
                              ),
                            ),
                          ),
                          _StatusBadge(
                            status: expense.paymentStatus,
                            color: accent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        expense.expenseNumber,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          expense.category.label,
                          DateFormat.yMMMd().format(expense.expenseDate),
                          if (expense.payeeName != null &&
                              expense.payeeName!.trim().isNotEmpty)
                            expense.payeeName!,
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Divider(
                        height: 1,
                        color: outline.withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroAmount(
                              label: AppStrings.totalAmountLabel,
                              value: Formatters.currencyPkr(expense.amount),
                            ),
                          ),
                          Expanded(
                            child: _HeroAmount(
                              label: AppStrings.amountPaid,
                              value: Formatters.currencyPkr(expense.paidAmount),
                              color: AppColors.success,
                            ),
                          ),
                          Expanded(
                            child: _HeroAmount(
                              label: due > 0.005
                                  ? AppStrings.amountDue
                                  : AppStrings.paymentStatus,
                              value: due > 0.005
                                  ? Formatters.currencyPkr(due)
                                  : expense.paymentStatus.label,
                              color: accent,
                              bold: true,
                              alignEnd: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroAmount extends StatelessWidget {
  const _HeroAmount({
    required this.label,
    required this.value,
    this.color,
    this.bold = false,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool bold;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
            fontSize: 13,
            color: color ?? theme.colorScheme.onSurface,
            height: 1.15,
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.status,
    required this.color,
  });

  final ExpensePaymentStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
