import 'package:equatable/equatable.dart';

import '../../domain/entities/customer.dart';
import '../../domain/entities/job_work_invoice.dart';
import '../../domain/entities/job_work_load.dart';
import '../../domain/entities/job_work_order.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sales_invoice.dart';
import '../../domain/entities/sales_order.dart';
import '../../domain/enums/customer_enums.dart';
import '../../domain/enums/invoice_enums.dart';
import '../../domain/enums/job_work_enums.dart';
import '../../domain/enums/sales_enums.dart';
import 'job_work_container_sync_helper.dart';
import 'sales_container_sync_helper.dart';

class CustomerFinancialSummary extends Equatable {
  const CustomerFinancialSummary({
    required this.customerId,
    required this.openingBalance,
    required this.totalRevenue,
    required this.totalPaid,
    required this.totalDue,
    required this.balanceStatus,
    this.openingBalancePaid = 0.0,
    this.openingBalanceRemaining = 0.0,
    this.orderPaid = 0.0,
    this.orderDue = 0.0,
    this.jobWorkRevenue = 0.0,
    this.jobWorkPaid = 0.0,
    this.jobWorkDue = 0.0,
    this.salesRevenue = 0.0,
    this.salesPaid = 0.0,
    this.salesDue = 0.0,
    this.unallocatedCredit = 0.0,
    this.nextDueDate,
    this.jobWorkOrderCount = 0,
    this.salesOrderCount = 0,
  });

  final String customerId;
  final double openingBalance;
  final double openingBalancePaid;
  final double openingBalanceRemaining;
  final double totalRevenue;
  final double totalPaid;
  final double totalDue;
  final double orderPaid;
  final double orderDue;
  final double jobWorkRevenue;
  final double jobWorkPaid;
  final double jobWorkDue;
  final double salesRevenue;
  final double salesPaid;
  final double salesDue;
  final double unallocatedCredit;
  final CustomerBalanceStatus balanceStatus;
  final DateTime? nextDueDate;
  final int jobWorkOrderCount;
  final int salesOrderCount;

  @override
  List<Object?> get props => [
    customerId,
    openingBalance,
    openingBalancePaid,
    openingBalanceRemaining,
    totalRevenue,
    totalPaid,
    totalDue,
    orderPaid,
    orderDue,
    jobWorkRevenue,
    jobWorkPaid,
    jobWorkDue,
    salesRevenue,
    salesPaid,
    salesDue,
    unallocatedCredit,
    balanceStatus,
    nextDueDate,
    jobWorkOrderCount,
    salesOrderCount,
  ];
}

abstract final class CustomerBalanceCalculator {
  /// Calculates real-time financial summary for a customer combining both Sales and Job Work.
  static CustomerFinancialSummary calculateCustomerSummary({
    required Customer customer,
    required List<SalesOrder> salesOrders,
    required List<SalesInvoice> salesInvoices,
    required List<JobWorkOrder> jobWorkOrders,
    required List<JobWorkLoad> jobWorkLoads,
    required List<JobWorkInvoice> jobWorkInvoices,
    required List<Payment> payments,
  }) {
    final customerId = customer.id;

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

    final validPayments = payments
        .where(
          (payment) =>
              payment.customerId == customerId &&
              payment.status != PaymentStatus.voided,
        )
        .toList();
    final openingBalancePayments = validPayments
        .where((payment) => payment.isOpeningBalancePayment)
        .toList();
    final orderPayments = validPayments
        .where((payment) => !payment.isOpeningBalancePayment)
        .toList();

    var salesRevenue = 0.0;
    var salesPaid = 0.0;
    DateTime? nextDueDate;

    // 1. Sales — prefer active single-order invoices (exclude Grand from orphan path).
    final coveredOrderIds = <String>{};
    for (final order in customerSalesOrders) {
      coveredOrderIds.add(order.id);
      final invoice = SalesContainerSyncHelper.preferActiveSingleInvoice(
        customerSalesInvoices.where((item) => item.salesOrderId == order.id),
      );
      final finance = SalesContainerSyncHelper.financeForOrder(
        order: order,
        invoice: invoice,
      );
      salesRevenue += finance.charges;
      salesPaid += finance.paid;

      final dueDate =
          invoice?.dueDate ??
          order.paymentDueDate ??
          order.expectedDeliveryDate;
      if (finance.due > 0 && dueDate != null) {
        if (nextDueDate == null || dueDate.isBefore(nextDueDate)) {
          nextDueDate = dueDate;
        }
      }
    }

    final agreementsWithOrders = customerSalesOrders
        .map((order) => order.agreementId?.trim() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    for (final invoice in customerSalesInvoices) {
      if (invoice.isGrandInvoice) {
        // Grand paid/charges already reflected via order rollups when orders exist.
        final agreementId = invoice.agreementId?.trim() ?? '';
        if (agreementId.isNotEmpty &&
            agreementsWithOrders.contains(agreementId)) {
          continue;
        }
        // Legacy/orphan grand with no linked active orders — count once.
      } else if (coveredOrderIds.contains(invoice.salesOrderId)) {
        continue;
      }

      salesRevenue += invoice.totalAmount;
      salesPaid += invoice.paidAmount;
      if (invoice.dueAmount > 0 && invoice.dueDate != null) {
        if (nextDueDate == null || invoice.dueDate!.isBefore(nextDueDate)) {
          nextDueDate = invoice.dueDate;
        }
      }
    }

    // 2. Job Work (container helper rollup)
    var jobWorkRevenue = 0.0;
    var jobWorkPaid = 0.0;

    for (final order in customerJobWorkOrders) {
      final orderInvoices = customerJobWorkInvoices
          .where((invoice) => invoice.jobWorkId == order.id)
          .toList();
      final siblingOrderIds = {
        for (final other in customerJobWorkOrders)
          if (other.id != order.id) other.id,
      };
      final finance = JobWorkContainerSyncHelper.rollupInvoiceFinance(
        order: order,
        loads: customerJobWorkLoads,
        invoices: orderInvoices,
        payments: orderPayments,
        siblingOrderIds: siblingOrderIds,
        attachDanglingCustomerPayments: siblingOrderIds.isEmpty,
      );

      jobWorkRevenue += finance.charges;
      jobWorkPaid += finance.paid;

      for (final invoice in orderInvoices) {
        if (invoice.dueAmount > 0 && invoice.dueDate != null) {
          if (nextDueDate == null || invoice.dueDate!.isBefore(nextDueDate)) {
            nextDueDate = invoice.dueDate;
          }
        }
      }
      final orderLoads = JobWorkContainerSyncHelper.activeLoadsForFinance(
        order,
        customerJobWorkLoads,
      );
      for (final load in orderLoads) {
        final date = load.paymentDueDate ?? order.paymentDueDate;
        if (load.balanceDue > 0 && date != null) {
          if (nextDueDate == null || date.isBefore(nextDueDate)) {
            nextDueDate = date;
          }
        }
      }
      if (orderLoads.isEmpty &&
          order.balanceDue > 0 &&
          order.paymentDueDate != null) {
        if (nextDueDate == null ||
            order.paymentDueDate!.isBefore(nextDueDate)) {
          nextDueDate = order.paymentDueDate;
        }
      }
    }

    final openingPaid = openingBalancePayments.fold<double>(
      0,
      (sum, payment) => sum + payment.amount,
    );
    final openingBalancePaid = double.parse(openingPaid.toStringAsFixed(2));
    final openingBalanceRemaining = double.parse(
      (customer.openingBalance - openingBalancePaid)
          .clamp(0.0, double.infinity)
          .toStringAsFixed(2),
    );

    final orderPaymentCash = orderPayments.fold<double>(
      0,
      (sum, payment) => sum + payment.amount,
    );

    final totalRevenue = double.parse(
      (salesRevenue + jobWorkRevenue).toStringAsFixed(2),
    );
    final rollupPaid = double.parse(
      (salesPaid + jobWorkPaid).toStringAsFixed(2),
    );
    final orderPaid = orderPayments.isNotEmpty
        ? double.parse(orderPaymentCash.toStringAsFixed(2))
        : rollupPaid;
    final jobWorkCash = orderPayments
        .where((payment) => payment.invoiceType == InvoiceType.jobWork)
        .fold<double>(0, (sum, payment) => sum + payment.amount);
    final salesCash = orderPayments
        .where((payment) => payment.invoiceType == InvoiceType.sales)
        .fold<double>(0, (sum, payment) => sum + payment.amount);
    final jobWorkRevenueRounded = double.parse(
      jobWorkRevenue.toStringAsFixed(2),
    );
    final salesRevenueRounded = double.parse(salesRevenue.toStringAsFixed(2));
    final jobWorkPaidDisplay = orderPayments.isEmpty
        ? double.parse(jobWorkPaid.toStringAsFixed(2))
        : double.parse(jobWorkCash.toStringAsFixed(2));
    final salesPaidDisplay = orderPayments.isEmpty
        ? double.parse(salesPaid.toStringAsFixed(2))
        : double.parse(salesCash.toStringAsFixed(2));
    final jobWorkDueDisplay = double.parse(
      (jobWorkRevenueRounded - jobWorkPaidDisplay)
          .clamp(0.0, double.infinity)
          .toStringAsFixed(2),
    );
    final salesDueDisplay = double.parse(
      (salesRevenueRounded - salesPaidDisplay)
          .clamp(0.0, double.infinity)
          .toStringAsFixed(2),
    );
    final totalPaid = double.parse(
      (orderPaid + openingBalancePaid).toStringAsFixed(2),
    );

    // Job Work / Sales cash stays on those orders. It must not pay down
    // the customer's opening balance.
    final orderNet = double.parse(
      (totalRevenue - orderPaid).toStringAsFixed(2),
    );
    final orderDue = orderNet > 0 ? orderNet : 0.0;
    final unallocatedCredit = orderNet < 0 ? (-orderNet) : 0.0;
    final totalDue = double.parse(
      (openingBalanceRemaining + orderDue).toStringAsFixed(2),
    );

    final CustomerBalanceStatus balanceStatus;
    if (unallocatedCredit > 0) {
      balanceStatus = CustomerBalanceStatus.inCredit;
      nextDueDate = null;
    } else if (totalDue <= 0) {
      balanceStatus = CustomerBalanceStatus.paidUp;
      nextDueDate = null;
    } else if (nextDueDate == null) {
      balanceStatus = CustomerBalanceStatus.outstanding;
    } else {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final dueDay = DateTime(
        nextDueDate.year,
        nextDueDate.month,
        nextDueDate.day,
      );
      final diff = dueDay.difference(today).inDays;

      if (diff < 0) {
        balanceStatus = CustomerBalanceStatus.overdue;
      } else if (diff == 0) {
        balanceStatus = CustomerBalanceStatus.dueToday;
      } else if (diff <= 7) {
        balanceStatus = CustomerBalanceStatus.dueSoon;
      } else {
        balanceStatus = CustomerBalanceStatus.outstanding;
      }
    }

    return CustomerFinancialSummary(
      customerId: customerId,
      openingBalance: customer.openingBalance,
      openingBalancePaid: openingBalancePaid,
      openingBalanceRemaining: openingBalanceRemaining,
      totalRevenue: totalRevenue,
      totalPaid: totalPaid,
      totalDue: totalDue,
      orderPaid: orderPaid,
      orderDue: orderDue,
      jobWorkRevenue: jobWorkRevenueRounded,
      jobWorkPaid: jobWorkPaidDisplay,
      jobWorkDue: jobWorkDueDisplay,
      salesRevenue: salesRevenueRounded,
      salesPaid: salesPaidDisplay,
      salesDue: salesDueDisplay,
      unallocatedCredit: unallocatedCredit,
      balanceStatus: balanceStatus,
      nextDueDate: nextDueDate,
      jobWorkOrderCount: customerJobWorkOrders.length,
      salesOrderCount: customerSalesOrders.length,
    );
  }
}
