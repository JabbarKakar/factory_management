import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/payment_repository.dart';
import '../../../domain/entities/customer.dart';
import '../../../domain/entities/payment.dart';
import '../../../domain/enums/app_module_enums.dart';
import '../../../domain/enums/invoice_enums.dart';
import '../../utils/user_permissions_context.dart';
import '../dialogs/app_confirm_dialog.dart';
import '../job_work/job_work_detail_section.dart';
import '../tile_options_menu.dart';
import 'record_opening_balance_payment_dialog.dart';

class CustomerOpeningBalanceSection extends StatelessWidget {
  const CustomerOpeningBalanceSection({
    required this.customer,
    required this.paid,
    required this.remaining,
    super.key,
  });

  final Customer customer;
  final double paid;
  final double remaining;

  bool get _hasOpeningBalance => customer.openingBalance > 0.005;

  @override
  Widget build(BuildContext context) {
    if (!_hasOpeningBalance) return const SizedBox.shrink();

    final canPay =
        remaining > 0.005 &&
        (context.userCanCreate(AppModule.customers) ||
            context.userCanEdit(AppModule.customers) ||
            context.userCanCreate(AppModule.sales) ||
            context.userCanCreate(AppModule.jobWork));
    final canEdit =
        context.userCanEdit(AppModule.customers) ||
        context.userCanEdit(AppModule.sales) ||
        context.userCanEdit(AppModule.jobWork);
    final canDelete = context.userCanDelete(AppModule.customers);
    final canManagePayments = canEdit || canDelete;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final borderColor = theme.colorScheme.outline.withValues(alpha: 0.4);

    return JobWorkDetailSection(
      title: AppStrings.openingBalanceTitle,
      icon: Icons.account_balance_wallet_outlined,
      action: canPay
          ? FilledButton(
              onPressed: () => RecordOpeningBalancePaymentDialog.show(
                context,
                customer: customer,
                remaining: remaining,
              ),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? 7 : 10,
                  vertical: isCompact ? 3 : 4,
                ),
                minimumSize: Size(0, isCompact ? 26 : 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: TextStyle(
                  fontSize: isCompact ? 10.5 : 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isCompact) ...[
                    const Icon(Icons.payments_outlined, size: 14),
                    const SizedBox(width: 4),
                  ],
                  const Text(AppStrings.payNow),
                ],
              ),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Table(
              border: TableBorder.all(color: borderColor, width: 1),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: const {
                0: FlexColumnWidth(1),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(1),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.55,
                    ),
                  ),
                  children: [
                    _TableCell(text: AppStrings.due, header: true),
                    _TableCell(text: AppStrings.paid, header: true),
                    _TableCell(text: AppStrings.remaining, header: true),
                  ],
                ),
                TableRow(
                  children: [
                    _TableCell(
                      text: Formatters.currency(
                        customer.openingBalance,
                        showSymbol: false,
                      ),
                    ),
                    _TableCell(
                      text: Formatters.currency(paid, showSymbol: false),
                      color: AppColors.success,
                    ),
                    _TableCell(
                      text: Formatters.currency(remaining, showSymbol: false),
                      emphasize: remaining > 0.005,
                      color: remaining > 0.005
                          ? theme.colorScheme.primary
                          : muted,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              AppStrings.paymentHistory,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<Payment>>(
              stream: getIt<PaymentRepository>().watchPaymentsForCustomer(
                factoryId: customer.factoryId,
                customerId: customer.id,
              ),
              builder: (context, snapshot) {
                final payments = (snapshot.data ?? const <Payment>[])
                    .where(
                      (payment) =>
                          payment.isOpeningBalancePayment &&
                          payment.status != PaymentStatus.voided,
                    )
                    .toList();

                if (payments.isEmpty) {
                  return Text(
                    AppStrings.noOpeningBalancePayments,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: muted,
                    ),
                  );
                }

                return Table(
                  border: TableBorder.all(color: borderColor, width: 1),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  columnWidths: {
                    0: const FlexColumnWidth(1.2),
                    1: const FlexColumnWidth(1),
                    2: const FlexColumnWidth(1.1),
                    if (canManagePayments) 3: const FixedColumnWidth(36),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.55),
                      ),
                      children: [
                        _TableCell(text: AppStrings.date, header: true),
                        _TableCell(text: AppStrings.method, header: true),
                        _TableCell(text: AppStrings.paid, header: true),
                        if (canManagePayments)
                          const _TableCell(text: '', header: true),
                      ],
                    ),
                    for (final payment in payments)
                      TableRow(
                        children: [
                          _TableCell(
                            text: DateFormat('d MMM yyyy').format(
                              payment.paymentDate,
                            ),
                          ),
                          _TableCell(text: payment.method.label),
                          _TableCell(
                            text: Formatters.currency(
                              payment.amount,
                              showSymbol: false,
                            ),
                            color: AppColors.success,
                          ),
                          if (canManagePayments)
                            _PaymentActionsCell(
                              payment: payment,
                              customer: customer,
                              remaining: remaining,
                              canEdit: canEdit,
                              canDelete: canDelete,
                            ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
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

class _PaymentActionsCell extends StatelessWidget {
  const _PaymentActionsCell({
    required this.payment,
    required this.customer,
    required this.remaining,
    required this.canEdit,
    required this.canDelete,
  });

  final Payment payment;
  final Customer customer;
  final double remaining;
  final bool canEdit;
  final bool canDelete;

  Future<void> _edit(BuildContext context) {
    return RecordOpeningBalancePaymentDialog.show(
      context,
      customer: customer,
      remaining: remaining,
      existingPayment: payment,
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deleteOpeningBalancePaymentTitle,
      message: AppStrings.deleteOpeningBalancePaymentMessage,
      confirmLabel: AppStrings.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await getIt<PaymentRepository>().deletePayment(payment.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(AppStrings.paymentDeleted)));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TileOptionsButton(
        actions: [
          if (canEdit)
            TileMenuAction(
              label: AppStrings.editPayment,
              icon: Icons.edit_outlined,
              onSelected: () => _edit(context),
            ),
          if (canDelete)
            TileMenuAction(
              label: AppStrings.deletePayment,
              icon: Icons.delete_outline_rounded,
              destructive: true,
              onSelected: () => _delete(context),
            ),
        ],
      ),
    );
  }
}
