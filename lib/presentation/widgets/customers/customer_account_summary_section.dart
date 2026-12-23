import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/services/customer_balance_calculator.dart';
import '../../../domain/entities/customer.dart';
import '../../../domain/enums/customer_enums.dart';
import '../job_work/job_work_detail_section.dart';

class CustomerAccountSummarySection extends StatelessWidget {
  const CustomerAccountSummarySection({
    required this.customer,
    required this.openingBalancePaid,
    required this.openingBalanceRemaining,
    this.summary,
    super.key,
  });

  final Customer customer;
  final double openingBalancePaid;
  final double openingBalanceRemaining;
  final CustomerFinancialSummary? summary;

  bool get _showOpeningBalance =>
      customer.openingBalance > 0.005 ||
      openingBalancePaid > 0.005 ||
      openingBalanceRemaining > 0.005;

  bool get _showJobWork {
    if (customer.serviceType == CustomerServiceType.buyer) return false;
    if (customer.serviceType == CustomerServiceType.other) {
      return (summary?.jobWorkOrderCount ?? 0) > 0 ||
          (summary?.jobWorkRevenue ?? 0) > 0.005 ||
          (summary?.jobWorkPaid ?? 0) > 0.005;
    }
    return true;
  }

  bool get _showSales {
    if (customer.serviceType == CustomerServiceType.jobWork) return false;
    if (customer.serviceType == CustomerServiceType.other) {
      return (summary?.salesOrderCount ?? 0) > 0 ||
          (summary?.salesRevenue ?? 0) > 0.005 ||
          (summary?.salesPaid ?? 0) > 0.005;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final orderPaid = summary?.orderPaid ?? 0;
    final orderRemaining =
        summary?.orderDue ??
        (customer.balance - openingBalanceRemaining)
            .clamp(0.0, double.infinity)
            .toDouble();
    final orderDueAmount = summary?.totalRevenue ?? (orderPaid + orderRemaining);
    final jobWorkDueAmount = summary?.jobWorkRevenue ??
        (customer.serviceType == CustomerServiceType.jobWork
            ? orderDueAmount
            : 0);
    final jobWorkPaid = summary?.jobWorkPaid ??
        (customer.serviceType == CustomerServiceType.jobWork ? orderPaid : 0);
    final jobWorkRemaining = summary?.jobWorkDue ??
        (customer.serviceType == CustomerServiceType.jobWork
            ? orderRemaining
            : 0);
    final salesDueAmount = summary?.salesRevenue ??
        (customer.serviceType == CustomerServiceType.buyer ? orderDueAmount : 0);
    final salesPaid = summary?.salesPaid ??
        (customer.serviceType == CustomerServiceType.buyer ? orderPaid : 0);
    final salesRemaining = summary?.salesDue ??
        (customer.serviceType == CustomerServiceType.buyer ? orderRemaining : 0);
    final totalDueAmount = customer.openingBalance + orderDueAmount;
    final totalPaid = summary?.totalPaid ?? customer.totalAmountPaid;
    final totalRemaining = summary?.totalDue ?? customer.balance;
    final unallocatedCredit = summary?.unallocatedCredit ?? 0;
    final muted = theme.colorScheme.onSurfaceVariant;
    final borderColor = theme.colorScheme.outline.withValues(alpha: 0.4);

    return JobWorkDetailSection(
      title: AppStrings.accountSummary,
      icon: Icons.payments_outlined,
      subtitle: '${AppStrings.paymentTerms}: ${customer.paymentTerms.label}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.creditLimit,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: muted,
                      fontSize: 11,
                    ),
                  ),
                ),
                Text(
                  Formatters.currencyPkr(customer.creditLimit),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Table(
              border: TableBorder.all(color: borderColor, width: 1),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: const {
                0: FlexColumnWidth(1.25),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(1),
                3: FlexColumnWidth(1.15),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.55,
                    ),
                  ),
                  children: [
                    _TableCell(
                      text: '',
                      header: true,
                    ),
                    _TableCell(text: AppStrings.due, header: true),
                    _TableCell(text: AppStrings.paid, header: true),
                    _TableCell(text: AppStrings.remaining, header: true),
                  ],
                ),
                if (_showOpeningBalance)
                  _amountRow(
                    context,
                    label: AppStrings.openingShort,
                    due: customer.openingBalance,
                    paid: openingBalancePaid,
                    remaining: openingBalanceRemaining,
                  ),
                if (_showJobWork)
                  _amountRow(
                    context,
                    label: AppStrings.jobWork,
                    due: jobWorkDueAmount,
                    paid: jobWorkPaid,
                    remaining: jobWorkRemaining,
                  ),
                if (_showSales)
                  _amountRow(
                    context,
                    label: AppStrings.sales,
                    due: salesDueAmount,
                    paid: salesPaid,
                    remaining: salesRemaining,
                  ),
                _amountRow(
                  context,
                  label: AppStrings.total,
                  due: totalDueAmount,
                  paid: totalPaid,
                  remaining: totalRemaining,
                  emphasize: true,
                ),
              ],
            ),
            if (unallocatedCredit > 0.005 || customer.nextDueDate != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (unallocatedCredit > 0.005)
                    Expanded(
                      child: Text(
                        '${AppStrings.availableCredit}: ${Formatters.currencyPkr(unallocatedCredit)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (customer.nextDueDate != null)
                    Expanded(
                      child: Text(
                        '${AppStrings.nextDueDate}: ${DateFormat.MMMd().format(customer.nextDueDate!)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  TableRow _amountRow(
    BuildContext context, {
    required String label,
    required double due,
    required double paid,
    required double remaining,
    bool emphasize = false,
  }) {
    final theme = Theme.of(context);
    return TableRow(
      decoration: emphasize
          ? BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.06),
            )
          : null,
      children: [
        _TableCell(text: label, emphasize: emphasize),
        _TableCell(
          text: Formatters.currency(due, showSymbol: false),
          emphasize: emphasize,
        ),
        _TableCell(
          text: Formatters.currency(paid, showSymbol: false),
          emphasize: emphasize,
          color: AppColors.success,
        ),
        _TableCell(
          text: Formatters.currency(remaining, showSymbol: false),
          emphasize: emphasize,
          color: remaining > 0.005
              ? (emphasize
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface)
              : theme.colorScheme.onSurfaceVariant,
        ),
      ],
    );
  }
}

class _TableCell extends StatelessWidget {
  const _TableCell({
    required this.text,
    this.header = false,
    this.emphasize = false,
    this.color,
  });

  final String text;
  final bool header;
  final bool emphasize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 1,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: header ? 10.5 : 11,
              fontWeight: header || emphasize ? FontWeight.w800 : FontWeight.w600,
              color: header ? muted : color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
