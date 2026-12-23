import '../../core/constants/app_strings.dart';
import '../../domain/entities/customer_statement.dart';
import '../../domain/entities/job_work_invoice.dart';
import '../../domain/entities/job_work_load.dart';
import '../../domain/entities/job_work_order.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sales_invoice.dart';
import '../../domain/entities/sales_order.dart';
import '../../domain/enums/invoice_enums.dart';
import '../../domain/enums/job_work_enums.dart';
import '../../domain/enums/sales_enums.dart';
import '../repositories/customer_repository.dart';
import '../repositories/job_work_invoice_repository.dart';
import '../repositories/job_work_load_repository.dart';
import '../repositories/job_work_repository.dart';
import '../repositories/payment_repository.dart';
import '../repositories/sales_invoice_repository.dart';
import '../repositories/sales_order_repository.dart';
import 'job_work_container_sync_helper.dart';
import 'sales_container_sync_helper.dart';

class CustomerStatementService {
  CustomerStatementService({
    required CustomerRepository customerRepository,
    required JobWorkInvoiceRepository jobWorkInvoiceRepository,
    required SalesInvoiceRepository salesInvoiceRepository,
    required PaymentRepository paymentRepository,
    required JobWorkRepository jobWorkRepository,
    required JobWorkLoadRepository jobWorkLoadRepository,
    required SalesOrderRepository salesOrderRepository,
  }) : _customerRepository = customerRepository,
       _jobWorkInvoiceRepository = jobWorkInvoiceRepository,
       _salesInvoiceRepository = salesInvoiceRepository,
       _paymentRepository = paymentRepository,
       _jobWorkRepository = jobWorkRepository,
       _jobWorkLoadRepository = jobWorkLoadRepository,
       _salesOrderRepository = salesOrderRepository;

  final CustomerRepository _customerRepository;
  final JobWorkInvoiceRepository _jobWorkInvoiceRepository;
  final SalesInvoiceRepository _salesInvoiceRepository;
  final PaymentRepository _paymentRepository;
  final JobWorkRepository _jobWorkRepository;
  final JobWorkLoadRepository _jobWorkLoadRepository;
  final SalesOrderRepository _salesOrderRepository;

  Future<CustomerStatement?> buildStatement({
    required String customerId,
    required DateTime fromDate,
    required DateTime toDate,
  }) async {
    final customer = await _customerRepository.getCustomer(customerId);
    if (customer == null) return null;

    final from = _startOfDay(fromDate);
    final to = _endOfDay(toDate);
    if (to.isBefore(from)) return null;

    final factoryId = customer.factoryId;
    final jobWorkInvoices = await _jobWorkInvoiceRepository
        .getInvoicesForCustomer(factoryId: factoryId, customerId: customerId);
    final salesInvoices = await _salesInvoiceRepository.getInvoicesForCustomer(
      factoryId: factoryId,
      customerId: customerId,
    );
    final payments = await _paymentRepository.getPaymentsForCustomer(
      factoryId: factoryId,
      customerId: customerId,
    );
    final jobWorkOrders = await _jobWorkRepository.getOrdersForCustomer(
      factoryId: factoryId,
      customerId: customerId,
    );
    final jobWorkLoads = await _jobWorkLoadRepository.getLoadsForCustomer(
      factoryId: factoryId,
      customerId: customerId,
    );
    final salesOrders = await _salesOrderRepository.getSalesOrdersForCustomer(
      factoryId: factoryId,
      customerId: customerId,
    );

    final transactions = <_StatementTxn>[
      ..._chargeTransactions(
        customerId: customerId,
        jobWorkOrders: jobWorkOrders,
        jobWorkLoads: jobWorkLoads,
        jobWorkInvoices: jobWorkInvoices,
        salesOrders: salesOrders,
        salesInvoices: salesInvoices,
      ),
      ...payments
          .where(
            (payment) =>
                payment.status != PaymentStatus.voided &&
                payment.amount > 0.005,
          )
          .map(_txnFromPayment),
    ]..sort((a, b) => a.date.compareTo(b.date));

    var openingBalance = customer.openingBalance;
    for (final txn in transactions) {
      if (txn.date.isBefore(from)) {
        openingBalance += txn.debit - txn.credit;
      }
    }

    final lines = <CustomerStatementLine>[];
    for (final txn in transactions) {
      if (txn.date.isBefore(from) || txn.date.isAfter(to)) continue;
      lines.add(
        CustomerStatementLine(
          date: txn.date,
          description: txn.description,
          reference: txn.reference,
          debit: txn.debit,
          credit: txn.credit,
        ),
      );
    }

    final closingBalance =
        openingBalance +
        lines.fold<double>(0, (sum, line) => sum + line.debit - line.credit);

    return CustomerStatement(
      customer: customer,
      fromDate: from,
      toDate: to,
      openingBalance: openingBalance,
      lines: lines,
      closingBalance: closingBalance,
    );
  }

  List<_StatementTxn> _chargeTransactions({
    required String customerId,
    required List<JobWorkOrder> jobWorkOrders,
    required List<JobWorkLoad> jobWorkLoads,
    required List<JobWorkInvoice> jobWorkInvoices,
    required List<SalesOrder> salesOrders,
    required List<SalesInvoice> salesInvoices,
  }) {
    final txns = <_StatementTxn>[];

    final customerJobWorkOrders = jobWorkOrders
        .where(
          (order) =>
              order.customerId == customerId &&
              order.status != JobWorkStatus.cancelled,
        )
        .toList();
    final customerJobWorkLoads = jobWorkLoads
        .where(
          (load) =>
              load.customerId == customerId &&
              load.status != JobWorkStatus.cancelled,
        )
        .toList();
    final customerJobWorkInvoices = jobWorkInvoices
        .where(
          (invoice) =>
              invoice.customerId == customerId &&
              invoice.status != InvoiceStatus.cancelled,
        )
        .toList();
    final cancelledJobWorkIds = jobWorkOrders
        .where(
          (order) =>
              order.customerId == customerId &&
              order.status == JobWorkStatus.cancelled,
        )
        .map((order) => order.id)
        .toSet();

    final coveredJobWorkInvoiceIds = <String>{};
    for (final order in customerJobWorkOrders) {
      final orderInvoices = customerJobWorkInvoices
          .where((invoice) => invoice.jobWorkId == order.id)
          .toList();
      final orderLoads = JobWorkContainerSyncHelper.activeLoadsForFinance(
        order,
        customerJobWorkLoads,
      );

      if (orderLoads.isNotEmpty) {
        for (final invoice in orderInvoices) {
          coveredJobWorkInvoiceIds.add(invoice.id);
        }
        for (final load in orderLoads) {
          final invoice = _invoiceForLoad(load, orderInvoices);
          if (invoice != null) {
            coveredJobWorkInvoiceIds.add(invoice.id);
          }
          final charges = JobWorkContainerSyncHelper.financeForLoad(
            load: load,
            invoice: invoice,
          ).charges;
          if (charges <= 0.005) continue;
          txns.add(
            _txnFromJobWorkCharge(
              load: load,
              invoice: invoice,
              charges: charges,
            ),
          );
        }
        continue;
      }

      final invoice = _grandOrFirstInvoice(orderInvoices);
      if (invoice != null) {
        coveredJobWorkInvoiceIds.add(invoice.id);
      }
      for (final orderInvoice in orderInvoices) {
        coveredJobWorkInvoiceIds.add(orderInvoice.id);
      }
      final charges = invoice?.totalAmount ?? order.finalCuttingCharges;
      if (charges <= 0.005) continue;
      txns.add(
        _txnFromJobWorkOrderCharge(
          order: order,
          invoice: invoice,
          charges: charges,
        ),
      );
    }

    for (final invoice in customerJobWorkInvoices) {
      if (coveredJobWorkInvoiceIds.contains(invoice.id)) continue;
      if (cancelledJobWorkIds.contains(invoice.jobWorkId)) continue;
      if (invoice.totalAmount <= 0.005) continue;
      txns.add(_txnFromJobWorkInvoice(invoice));
    }

    final customerSalesOrders = salesOrders
        .where(
          (order) =>
              order.customerId == customerId &&
              order.status != SalesOrderStatus.cancelled,
        )
        .toList();
    final customerSalesInvoices = salesInvoices
        .where(
          (invoice) =>
              invoice.customerId == customerId &&
              invoice.status != InvoiceStatus.cancelled,
        )
        .toList();
    final cancelledSalesOrderIds = salesOrders
        .where(
          (order) =>
              order.customerId == customerId &&
              order.status == SalesOrderStatus.cancelled,
        )
        .map((order) => order.id)
        .toSet();

    final coveredOrderIds = <String>{};
    for (final order in customerSalesOrders) {
      coveredOrderIds.add(order.id);
      final invoice = SalesContainerSyncHelper.preferActiveSingleInvoice(
        customerSalesInvoices.where((item) => item.salesOrderId == order.id),
      );
      final charges = SalesContainerSyncHelper.financeForOrder(
        order: order,
        invoice: invoice,
      ).charges;
      if (charges <= 0.005) continue;
      txns.add(
        _txnFromSalesCharge(order: order, invoice: invoice, charges: charges),
      );
    }

    final agreementsWithOrders = customerSalesOrders
        .map((order) => order.agreementId?.trim() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    for (final invoice in customerSalesInvoices) {
      if (invoice.isGrandInvoice) {
        final agreementId = invoice.agreementId?.trim() ?? '';
        if (agreementId.isNotEmpty &&
            agreementsWithOrders.contains(agreementId)) {
          continue;
        }
      } else if (coveredOrderIds.contains(invoice.salesOrderId) ||
          cancelledSalesOrderIds.contains(invoice.salesOrderId)) {
        continue;
      }
      if (invoice.totalAmount <= 0.005) continue;
      txns.add(_txnFromSalesInvoice(invoice));
    }

    return txns;
  }

  JobWorkInvoice? _invoiceForLoad(
    JobWorkLoad load,
    List<JobWorkInvoice> invoices,
  ) {
    for (final invoice in invoices) {
      if (invoice.isGrandInvoice) continue;
      if ((invoice.loadId?.trim() ?? '') == load.id) return invoice;
    }
    final invoiceId = load.invoiceId?.trim() ?? '';
    if (invoiceId.isEmpty) return null;
    for (final invoice in invoices) {
      if (invoice.id == invoiceId && !invoice.isGrandInvoice) return invoice;
    }
    return null;
  }

  JobWorkInvoice? _grandOrFirstInvoice(List<JobWorkInvoice> invoices) {
    for (final invoice in invoices) {
      if (invoice.isGrandInvoice) return invoice;
    }
    return invoices.isEmpty ? null : invoices.first;
  }

  _StatementTxn _txnFromJobWorkCharge({
    required JobWorkLoad load,
    required JobWorkInvoice? invoice,
    required double charges,
  }) {
    final refs = <String>[
      if (invoice != null) invoice.invoiceNumber,
      if (load.jobWorkNumber.isNotEmpty) load.jobWorkNumber,
      if (load.loadNumber.trim().isNotEmpty) load.loadNumber.trim(),
    ];
    return _StatementTxn(
      date: invoice?.createdAt ?? load.receivedDate,
      description: invoice != null
          ? AppStrings.invoiceTypeJobWork
          : AppStrings.jobWorkCharges,
      reference: refs.join(' · '),
      debit: charges,
      credit: 0,
    );
  }

  _StatementTxn _txnFromJobWorkOrderCharge({
    required JobWorkOrder order,
    required JobWorkInvoice? invoice,
    required double charges,
  }) {
    final refs = <String>[
      if (invoice != null) invoice.invoiceNumber,
      if (order.jobWorkNumber.isNotEmpty) order.jobWorkNumber,
    ];
    return _StatementTxn(
      date: invoice?.createdAt ?? order.receivedDate,
      description: invoice != null
          ? AppStrings.invoiceTypeJobWork
          : AppStrings.jobWorkCharges,
      reference: refs.join(' · '),
      debit: charges,
      credit: 0,
    );
  }

  _StatementTxn _txnFromSalesCharge({
    required SalesOrder order,
    required SalesInvoice? invoice,
    required double charges,
  }) {
    final refs = <String>[
      if (invoice != null) invoice.invoiceNumber,
      if (order.orderNumber.isNotEmpty) order.orderNumber,
    ];
    return _StatementTxn(
      date: invoice?.createdAt ?? order.orderDate,
      description: invoice != null
          ? AppStrings.invoiceTypeSales
          : AppStrings.salesCharges,
      reference: refs.join(' · '),
      debit: charges,
      credit: 0,
    );
  }

  _StatementTxn _txnFromJobWorkInvoice(JobWorkInvoice invoice) {
    final refs = <String>[
      invoice.invoiceNumber,
      if (invoice.jobWorkNumber.isNotEmpty) invoice.jobWorkNumber,
      if (invoice.loadNumber != null && invoice.loadNumber!.trim().isNotEmpty)
        invoice.loadNumber!.trim(),
    ];
    return _StatementTxn(
      date: invoice.createdAt,
      description: AppStrings.invoiceTypeJobWork,
      reference: refs.join(' · '),
      debit: invoice.totalAmount,
      credit: 0,
    );
  }

  _StatementTxn _txnFromSalesInvoice(SalesInvoice invoice) {
    return _StatementTxn(
      date: invoice.createdAt,
      description: AppStrings.invoiceTypeSales,
      reference: invoice.invoiceNumber,
      debit: invoice.totalAmount,
      credit: 0,
    );
  }

  _StatementTxn _txnFromPayment(Payment payment) {
    return _StatementTxn(
      date: payment.paymentDate,
      description: payment.isOpeningBalancePayment
          ? AppStrings.openingBalancePayment
          : AppStrings.paymentReceived,
      reference: payment.isOpeningBalancePayment
          ? AppStrings.openingBalance
          : payment.invoiceNumber,
      debit: 0,
      credit: payment.amount,
    );
  }

  DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _endOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day, 23, 59, 59, 999);
}

class _StatementTxn {
  const _StatementTxn({
    required this.date,
    required this.description,
    required this.reference,
    required this.debit,
    required this.credit,
  });

  final DateTime date;
  final String description;
  final String reference;
  final double debit;
  final double credit;
}
