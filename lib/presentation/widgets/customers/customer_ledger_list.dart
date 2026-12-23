import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../payment_reminder_action_bar.dart';
import 'customer_ledger_entry.dart';

class CustomerLedgerList extends StatelessWidget {
  const CustomerLedgerList({
    required this.entries,
    required this.customerId,
    required this.customerName,
    super.key,
  });

  final List<CustomerLedgerEntry> entries;
  final String customerId;
  final String customerName;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          CustomerLedgerRow(
            entry: entries[i],
            customerId: customerId,
            customerName: customerName,
          ),
          if (i < entries.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class CustomerLedgerRow extends StatelessWidget {
  const CustomerLedgerRow({
    required this.entry,
    required this.customerId,
    required this.customerName,
    super.key,
  });

  final CustomerLedgerEntry entry;
  final String customerId;
  final String customerName;

  @override
  Widget build(BuildContext context) {
    if (entry.kind == CustomerLedgerEntryKind.outstanding) {
      return _OutstandingLedgerCard(
        entry: entry,
        customerId: customerId,
        customerName: customerName,
      );
    }

    return _CompactLedgerRow(entry: entry);
  }
}

class _OutstandingLedgerCard extends StatelessWidget {
  const _OutstandingLedgerCard({
    required this.entry,
    required this.customerId,
    required this.customerName,
  });

  final CustomerLedgerEntry entry;
  final String customerId;
  final String customerName;

  @override
  Widget build(BuildContext context) {
    final accent = entry.isOverdue ? AppColors.overdue : AppColors.dueSoon;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final dateLabel = DateFormat.yMMMd().format(entry.date);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.receipt_long_outlined, size: 18, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${entry.reference} · $dateLabel',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  Formatters.currencyPkr(entry.amount),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              entry.subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 8),
            PaymentReminderActionBar(
              invoiceId: entry.invoiceId!,
              customerId: customerId,
              customerName: customerName,
              invoiceNumber: entry.invoiceNumber!,
              invoiceType: entry.invoiceType!,
              amountDue: entry.amount,
              dueDate: entry.dueDate,
              isOverdue: entry.isOverdue,
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactLedgerRow extends StatelessWidget {
  const _CompactLedgerRow({required this.entry});

  final CustomerLedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final scheme = Theme.of(context).colorScheme;
    final dateLabel = DateFormat.yMMMd().format(entry.date);

    final (icon, iconColor, amountText, amountColor) = switch (entry.kind) {
      CustomerLedgerEntryKind.settled => (
        Icons.check_circle_outline,
        muted,
        Formatters.currencyPkr(entry.amount),
        muted,
      ),
      CustomerLedgerEntryKind.payment => (
        Icons.payments_outlined,
        scheme.primary,
        '-${Formatters.currencyPkr(entry.amount)}',
        scheme.primary,
      ),
      CustomerLedgerEntryKind.outstanding => (
        Icons.receipt_long_outlined,
        scheme.error,
        Formatters.currencyPkr(entry.amount),
        scheme.error,
      ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: entry.kind == CustomerLedgerEntryKind.settled
                        ? muted
                        : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.reference} · ${entry.subtitle} · $dateLabel',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amountText,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: amountColor,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
