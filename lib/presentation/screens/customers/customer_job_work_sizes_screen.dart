import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../data/repositories/job_work_collection_repository.dart';
import '../../../data/repositories/job_work_load_repository.dart';
import '../../../data/repositories/job_work_repository.dart';
import '../../../data/services/customer_job_work_stock_summary.dart';
import '../../../domain/entities/customer.dart';
import '../../widgets/customers/customer_job_work_sizes_table.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/job_work/job_work_detail_row.dart';
import '../../widgets/job_work/job_work_detail_section.dart';

class CustomerJobWorkSizesScreen extends StatefulWidget {
  const CustomerJobWorkSizesScreen({required this.customerId, super.key});

  final String customerId;

  @override
  State<CustomerJobWorkSizesScreen> createState() =>
      _CustomerJobWorkSizesScreenState();
}

class _CustomerJobWorkSizesScreenState
    extends State<CustomerJobWorkSizesScreen> {
  Customer? _customer;
  CustomerJobWorkStockSummary? _summary;
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final customer = await getIt<CustomerRepository>().getCustomer(
        widget.customerId,
      );
      if (customer == null) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _errorMessage = AppStrings.customerNotFound;
        });
        return;
      }

      final orders = await getIt<JobWorkRepository>().getOrdersForCustomer(
        factoryId: customer.factoryId,
        customerId: customer.id,
      );
      final loads = await getIt<JobWorkLoadRepository>().getLoadsForCustomer(
        factoryId: customer.factoryId,
        customerId: customer.id,
      );
      final collections = await getIt<JobWorkCollectionRepository>()
          .getCollectionsForCustomer(
            factoryId: customer.factoryId,
            customerId: customer.id,
          );

      if (!mounted) return;
      setState(() {
        _customer = customer;
        _summary = CustomerJobWorkStockSummary.build(
          orders: orders,
          loads: loads,
          collections: collections,
        );
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = AppStrings.customerJobWorkSizesLoadError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = _customer;
    final summary = _summary;
    final isInitialLoad = _loading && customer == null;
    final isRefreshing = _loading && customer != null;
    final appBarForeground =
        Theme.of(context).appBarTheme.foregroundColor ??
        Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(AppStrings.customerJobWorkSizes),
            if (customer != null)
              Text(
                customer.name,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: appBarForeground.withValues(alpha: 0.78),
                  fontWeight: FontWeight.w500,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        bottom: isRefreshing
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: isInitialLoad
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? EmptyStateView(
              icon: Icons.error_outline,
              title: _errorMessage!,
              action: FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text(AppStrings.retry),
              ),
            )
          : customer == null || summary == null
          ? const SizedBox.shrink()
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.only(top: 12, bottom: 24),
                children: [
                  JobWorkDetailSection(
                    title: AppStrings.allTimeTotals,
                    subtitle: AppStrings.customerJobWorkSizesSubtitle,
                    subtitleMaxLines: 2,
                    icon: Icons.content_cut_outlined,
                    child: JobWorkDetailRows(
                      rows: [
                        JobWorkDetailRow(
                          label: AppStrings.jobWorkOrdersLabel,
                          value: '${summary.jobWorkCount}',
                        ),
                        JobWorkDetailRow(
                          label: AppStrings.loads,
                          value: '${summary.loadCount}',
                        ),
                        JobWorkDetailRow(
                          label: AppStrings.totalPieces,
                          value: '${summary.totals.totalPieces}',
                        ),
                        JobWorkDetailRow(
                          label: AppStrings.collectedPiecesShort,
                          value: '${summary.totals.collectedPieces}',
                        ),
                        JobWorkDetailRow(
                          label: AppStrings.remainingPiecesShort,
                          value: '${summary.totals.remainingPieces}',
                          bold: summary.totals.remainingPieces > 0,
                          highlight: summary.totals.remainingPieces > 0,
                        ),
                        JobWorkDetailRow(
                          label: AppStrings.totalSquareFeet,
                          value: summary.totals.totalSquareFeet.toStringAsFixed(
                            2,
                          ),
                        ),
                        JobWorkDetailRow(
                          label: AppStrings.collectedSquareFeetShort,
                          value: summary.totals.collectedSquareFeet
                              .toStringAsFixed(2),
                        ),
                        JobWorkDetailRow(
                          label: AppStrings.remainingSquareFeetShort,
                          value: summary.totals.remainingSquareFeet
                              .toStringAsFixed(2),
                          bold: summary.totals.remainingSquareFeet > 0.001,
                          highlight: summary.totals.remainingSquareFeet > 0.001,
                        ),
                      ],
                    ),
                  ),
                  if (!summary.hasProduction)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Text(
                        AppStrings.noCustomerJobWorkSizes,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(fontSize: 12),
                      ),
                    )
                  else ...[
                    CustomerJobWorkSizesTable(
                      title: AppStrings.smallSizes,
                      rows: summary.smallSizes,
                    ),
                    CustomerJobWorkSizesTable(
                      title: AppStrings.largeSizes,
                      rows: summary.largeSizes,
                    ),
                    CustomerJobWorkSizesTable(
                      title: AppStrings.otherSizes,
                      rows: summary.otherSizes,
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
