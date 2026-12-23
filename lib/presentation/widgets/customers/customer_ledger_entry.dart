import '../../../core/constants/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/job_work_invoice.dart';
import '../../../domain/entities/payment.dart';
import '../../../domain/entities/sales_invoice.dart';
import '../../../domain/enums/invoice_enums.dart';

enum CustomerLedgerEntryKind { outstanding, settled, payment }

class CustomerLedgerEntry {
  const CustomerLedgerEntry({
    required this.date,
    required this.title,
    required this.reference,
    required this.subtitle,
    required this.amount,
    required this.kind,
    this.invoiceId,
    this.invoiceNumber,
    this.invoiceType,
    this.dueDate,
    this.isOverdue = false,
  });

  final DateTime date;
  final String title;
  final String reference;
  final String subtitle;
  final double amount;
  final CustomerLedgerEntryKind kind;
  final String? invoiceId;
  final String? invoiceNumber;
  final InvoiceType? invoiceType;
  final DateTime? dueDate;
  final bool isOverdue;
}

abstract final class CustomerLedgerEntries {
  static List<CustomerLedgerEntry> build({
    required List<JobWorkInvoice> jobWorkInvoices,
    required List<SalesInvoice> salesInvoices,
    required List<Payment> payments,
  }) {
    final entries = <CustomerLedgerEntry>[
      ...jobWorkInvoices.map(fromJobWorkInvoice),
      ...salesInvoices.map(fromSalesInvoice),
      ...payments.where((payment) => payment.amount > 0.005).map(fromPayment),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return entries;
  }

  static List<CustomerLedgerEntry> inRange({
    required List<CustomerLedgerEntry> entries,
    required DateTime fromDate,
    required DateTime toDate,
  }) {
    final from = DateTime(fromDate.year, fromDate.month, fromDate.day);
    final to = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59, 999);
    return entries
        .where((entry) => !entry.date.isBefore(from) && !entry.date.isAfter(to))
        .toList();
  }

  static CustomerLedgerEntry fromJobWorkInvoice(JobWorkInvoice invoice) {
    final isSettled = invoice.dueAmount <= 0;
    return CustomerLedgerEntry(
      date: invoice.createdAt,
      title: '${AppStrings.invoiceTypeJobWork} ${invoice.invoiceNumber}',
      reference: [
        invoice.jobWorkNumber,
        if (invoice.loadNumber != null && invoice.loadNumber!.isNotEmpty)
          invoice.loadNumber!,
      ].join(' · '),
      subtitle: isSettled
          ? invoice.status.label
          : '${Formatters.currencyPkr(invoice.dueAmount)} ${AppStrings.ledgerAmountDue}',
      amount: isSettled ? invoice.totalAmount : invoice.dueAmount,
      kind: isSettled
          ? CustomerLedgerEntryKind.settled
          : CustomerLedgerEntryKind.outstanding,
      invoiceId: isSettled ? null : invoice.id,
      invoiceNumber: isSettled ? null : invoice.invoiceNumber,
      invoiceType: isSettled ? null : InvoiceType.jobWork,
      dueDate: invoice.dueDate,
      isOverdue: invoice.status == InvoiceStatus.overdue,
    );
  }

  static CustomerLedgerEntry fromSalesInvoice(SalesInvoice invoice) {
    final isSettled = invoice.dueAmount <= 0;
    return CustomerLedgerEntry(
      date: invoice.createdAt,
      title: '${AppStrings.invoiceTypeSales} ${invoice.invoiceNumber}',
      reference: invoice.orderNumber,
      subtitle: isSettled
          ? invoice.status.label
          : '${Formatters.currencyPkr(invoice.dueAmount)} ${AppStrings.ledgerAmountDue}',
      amount: isSettled ? invoice.totalAmount : invoice.dueAmount,
      kind: isSettled
          ? CustomerLedgerEntryKind.settled
          : CustomerLedgerEntryKind.outstanding,
      invoiceId: isSettled ? null : invoice.id,
      invoiceNumber: isSettled ? null : invoice.invoiceNumber,
      invoiceType: isSettled ? null : InvoiceType.sales,
      dueDate: invoice.dueDate,
      isOverdue: invoice.status == InvoiceStatus.overdue,
    );
  }

  static CustomerLedgerEntry fromPayment(Payment payment) {
    return CustomerLedgerEntry(
      date: payment.paymentDate,
      title: payment.isOpeningBalancePayment
          ? AppStrings.openingBalancePayment
          : AppStrings.paymentReceived,
      reference: payment.isOpeningBalancePayment
          ? AppStrings.openingBalance
          : payment.invoiceNumber,
      subtitle: payment.method.label,
      amount: payment.amount,
      kind: CustomerLedgerEntryKind.payment,
    );
  }
}
