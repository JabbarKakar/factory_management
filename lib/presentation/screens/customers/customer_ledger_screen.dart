import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../data/repositories/job_work_invoice_repository.dart';
import '../../../data/repositories/payment_repository.dart';
import '../../../data/repositories/sales_invoice_repository.dart';
import '../../../domain/entities/customer.dart';
import '../../widgets/customers/customer_ledger_entry.dart';
import '../../widgets/customers/customer_ledger_list.dart';
import '../../widgets/customers/customer_statement_date_range_section.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/job_work/job_work_detail_section.dart';

class CustomerLedgerScreen extends StatefulWidget {
  const CustomerLedgerScreen({required this.customerId, super.key});

  final String customerId;

  @override
  State<CustomerLedgerScreen> createState() => _CustomerLedgerScreenState();
}

class _CustomerLedgerScreenState extends State<CustomerLedgerScreen> {
  static const _pageSize = 20;

  final _scrollController = ScrollController();

  late DateTime _fromDate;
  late DateTime _toDate;

  Customer? _customer;
  List<CustomerLedgerEntry> _entries = const [];
  int _visibleCount = _pageSize;
  bool _loading = true;
  bool _loadingMore = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month);
    _toDate = now;
    _scrollController.addListener(_onScroll);
    _loadLedger();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loadingMore) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (currentScroll >= maxScroll * 0.85) {
      _loadNextPage();
    }
  }

  void _loadNextPage() {
    if (_visibleCount >= _entries.length) return;
    setState(() => _loadingMore = true);
    Future<void>.delayed(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      setState(() {
        _visibleCount = (_visibleCount + _pageSize).clamp(0, _entries.length);
        _loadingMore = false;
      });
    });
  }

  Future<void> _loadLedger() async {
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

      final jobWorkInvoices = await getIt<JobWorkInvoiceRepository>()
          .getInvoicesForCustomer(
            factoryId: customer.factoryId,
            customerId: customer.id,
          );
      final salesInvoices = await getIt<SalesInvoiceRepository>()
          .getInvoicesForCustomer(
            factoryId: customer.factoryId,
            customerId: customer.id,
          );
      final payments = await getIt<PaymentRepository>().getPaymentsForCustomer(
        factoryId: customer.factoryId,
        customerId: customer.id,
      );

      final entries = CustomerLedgerEntries.inRange(
        entries: CustomerLedgerEntries.build(
          jobWorkInvoices: jobWorkInvoices,
          salesInvoices: salesInvoices,
          payments: payments,
        ),
        fromDate: _fromDate,
        toDate: _toDate,
      );

      if (!mounted) return;
      setState(() {
        _customer = customer;
        _entries = entries;
        _visibleCount = _pageSize;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = AppStrings.ledgerLoadError;
      });
    }
  }

  Future<void> _pickFromDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate,
      firstDate: DateTime(2020),
      lastDate: _toDate,
    );
    if (picked == null) return;
    setState(() => _fromDate = picked);
    await _loadLedger();
  }

  Future<void> _pickToDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate,
      firstDate: _fromDate,
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() => _toDate = picked);
    await _loadLedger();
  }

  @override
  Widget build(BuildContext context) {
    final customer = _customer;
    final isInitialLoad = _loading && customer == null;
    final isRefreshing = _loading && customer != null;
    final appBarForeground =
        Theme.of(context).appBarTheme.foregroundColor ??
        Theme.of(context).colorScheme.onSurface;
    final visible = _entries.take(_visibleCount).toList();
    final hasMore = _visibleCount < _entries.length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(AppStrings.accountLedger),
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
                onPressed: _loadLedger,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text(AppStrings.retry),
              ),
            )
          : customer == null
          ? const SizedBox.shrink()
          : RefreshIndicator(
              onRefresh: _loadLedger,
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  CustomerStatementDateRangeSection(
                    title: AppStrings.ledgerPeriod,
                    fromDate: _fromDate,
                    toDate: _toDate,
                    onPickFrom: _pickFromDate,
                    onPickTo: _pickToDate,
                    enabled: !_loading,
                  ),
                  JobWorkDetailSection(
                    title: AppStrings.accountLedger,
                    icon: Icons.account_balance_wallet_outlined,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: _entries.isEmpty
                          ? Text(
                              AppStrings.noLedgerActivityInPeriod,
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(fontSize: 11),
                            )
                          : Column(
                              children: [
                                CustomerLedgerList(
                                  entries: visible,
                                  customerId: customer.id,
                                  customerName: customer.name,
                                ),
                                if (hasMore || _loadingMore) ...[
                                  const SizedBox(height: 12),
                                  const Center(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
