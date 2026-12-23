import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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
import '../job_work/job_work_detail_row.dart';
import '../job_work/job_work_detail_section.dart';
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
    final canDelete = context.userCanDelete(AppModule.customers);
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    return JobWorkDetailSection(
      title: AppStrings.openingBalance,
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
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            JobWorkDetailRows(
              rows: [
                JobWorkDetailRow(
                  label: AppStrings.openingBalance,
                  value: Formatters.currencyPkr(customer.openingBalance),
                ),
                JobWorkDetailRow(
                  label: AppStrings.openingBalancePaid,
                  value: Formatters.currencyPkr(paid),
                ),
                JobWorkDetailRow(
                  label: AppStrings.openingBalanceRemaining,
                  value: Formatters.currencyPkr(remaining),
                  bold: true,
                  highlight: remaining > 0.005,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              AppStrings.openingBalancePaymentHistory,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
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
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  );
                }

                return Column(
                  children: [
                    for (final payment in payments)
                      _OpeningBalancePaymentRow(
                        payment: payment,
                        canDelete: canDelete,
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

class _OpeningBalancePaymentRow extends StatelessWidget {
  const _OpeningBalancePaymentRow({
    required this.payment,
    required this.canDelete,
  });

  final Payment payment;
  final bool canDelete;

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
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Formatters.currencyPkr(payment.amount),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  '${payment.method.label} · ${DateFormat.yMMMd().format(payment.paymentDate)}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              onPressed: () => _delete(context),
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: AppStrings.deletePayment,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}
