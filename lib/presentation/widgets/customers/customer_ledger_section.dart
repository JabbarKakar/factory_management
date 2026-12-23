import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../data/repositories/job_work_invoice_repository.dart';
import '../../../data/repositories/payment_repository.dart';
import '../../../data/repositories/sales_invoice_repository.dart';
import '../../../domain/entities/job_work_invoice.dart';
import '../../../domain/entities/payment.dart';
import '../../../domain/entities/sales_invoice.dart';
import '../../routes/route_paths.dart';
import '../job_work/job_work_detail_section.dart';
import 'customer_ledger_entry.dart';
import 'customer_ledger_list.dart';

class CustomerLedgerSection extends StatefulWidget {
  const CustomerLedgerSection({
    required this.factoryId,
    required this.customerId,
    required this.customerName,
    super.key,
  });

  final String factoryId;
  final String customerId;
  final String customerName;

  @override
  State<CustomerLedgerSection> createState() => _CustomerLedgerSectionState();
}

class _CustomerLedgerSectionState extends State<CustomerLedgerSection> {
  static const _previewCount = 3;

  late Stream<List<JobWorkInvoice>> _jobWorkStream;
  late Stream<List<SalesInvoice>> _salesStream;
  late Stream<List<Payment>> _paymentStream;

  @override
  void initState() {
    super.initState();
    _bindStreams();
  }

  @override
  void didUpdateWidget(CustomerLedgerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.factoryId != widget.factoryId ||
        oldWidget.customerId != widget.customerId) {
      _bindStreams();
    }
  }

  void _bindStreams() {
    _jobWorkStream = getIt<JobWorkInvoiceRepository>().watchInvoicesForCustomer(
      factoryId: widget.factoryId,
      customerId: widget.customerId,
    );
    _salesStream = getIt<SalesInvoiceRepository>().watchInvoicesForCustomer(
      factoryId: widget.factoryId,
      customerId: widget.customerId,
    );
    _paymentStream = getIt<PaymentRepository>().watchPaymentsForCustomer(
      factoryId: widget.factoryId,
      customerId: widget.customerId,
    );
  }

  void _openFullLedger() {
    context.push(RoutePaths.customerLedger(widget.customerId));
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: JobWorkDetailSection(
        title: AppStrings.accountLedger,
        icon: Icons.account_balance_wallet_outlined,
        action: FilledButton(
          onPressed: _openFullLedger,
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
                const Icon(Icons.list_alt_outlined, size: 14),
                const SizedBox(width: 4),
              ],
              const Text(AppStrings.viewAll),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.ledgerOpeningBalanceNote,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  height: 1.35,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              StreamBuilder<List<JobWorkInvoice>>(
                stream: _jobWorkStream,
                builder: (context, jobWorkSnapshot) {
                  return StreamBuilder<List<SalesInvoice>>(
                    stream: _salesStream,
                    builder: (context, salesSnapshot) {
                      return StreamBuilder<List<Payment>>(
                        stream: _paymentStream,
                        builder: (context, paymentSnapshot) {
                          final entries = CustomerLedgerEntries.build(
                            jobWorkInvoices: jobWorkSnapshot.data ?? const [],
                            salesInvoices: salesSnapshot.data ?? const [],
                            payments: paymentSnapshot.data ?? const [],
                          );

                          if (entries.isEmpty) {
                            return Text(
                              AppStrings.noLedgerActivity,
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(fontSize: 11),
                            );
                          }

                          final visible = entries.take(_previewCount).toList();
                          final hasMore = entries.length > visible.length;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (hasMore) ...[
                                Text(
                                  AppStrings.showingLatestLedger,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontSize: 11,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              CustomerLedgerList(
                                entries: visible,
                                customerId: widget.customerId,
                                customerName: widget.customerName,
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
