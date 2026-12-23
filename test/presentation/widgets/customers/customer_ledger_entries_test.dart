import 'package:factory_management/domain/entities/job_work_invoice.dart';
import 'package:factory_management/domain/entities/payment.dart';
import 'package:factory_management/domain/entities/sales_invoice.dart';
import 'package:factory_management/domain/enums/invoice_enums.dart';
import 'package:factory_management/presentation/widgets/customers/customer_ledger_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  JobWorkInvoice jobWorkInvoice({
    required String id,
    required DateTime createdAt,
    double dueAmount = 0,
  }) {
    return JobWorkInvoice(
      id: id,
      invoiceNumber: 'JWI-$id',
      factoryId: 'factory-1',
      jobWorkId: 'jw-1',
      jobWorkNumber: 'JW-1',
      customerId: 'cust-1',
      customerName: 'Basir',
      lineItems: const [],
      totalAmount: 1000,
      paidAmount: 1000 - dueAmount,
      dueAmount: dueAmount,
      status: dueAmount > 0 ? InvoiceStatus.unpaid : InvoiceStatus.paid,
      createdAt: createdAt,
    );
  }

  SalesInvoice salesInvoice({required String id, required DateTime createdAt}) {
    return SalesInvoice(
      id: id,
      invoiceNumber: 'SI-$id',
      factoryId: 'factory-1',
      salesOrderId: 'so-1',
      orderNumber: 'ORD-1',
      customerId: 'cust-1',
      customerName: 'Basir',
      lineItems: const [],
      totalAmount: 500,
      paidAmount: 500,
      dueAmount: 0,
      status: InvoiceStatus.paid,
      createdAt: createdAt,
    );
  }

  Payment payment({
    required String id,
    required DateTime date,
    double amount = 200,
  }) {
    return Payment(
      id: id,
      factoryId: 'factory-1',
      customerId: 'cust-1',
      customerName: 'Basir',
      invoiceId: id,
      invoiceType: InvoiceType.sales,
      invoiceNumber: 'ORD-1',
      amount: amount,
      method: PaymentMethod.cash,
      paymentDate: date,
      createdAt: date,
    );
  }

  test('builds newest-first ledger entries and skips zero-amount payments', () {
    final entries = CustomerLedgerEntries.build(
      jobWorkInvoices: [
        jobWorkInvoice(id: '1', createdAt: DateTime(2026, 12, 10)),
      ],
      salesInvoices: [salesInvoice(id: '1', createdAt: DateTime(2026, 12, 12))],
      payments: [
        payment(id: 'p1', date: DateTime(2026, 12, 11)),
        payment(id: 'p0', date: DateTime(2026, 12, 13), amount: 0),
      ],
    );

    expect(entries.map((entry) => entry.date), [
      DateTime(2026, 12, 12),
      DateTime(2026, 12, 11),
      DateTime(2026, 12, 10),
    ]);
  });

  test('keeps only entries inside the selected ledger period', () {
    final entries = CustomerLedgerEntries.build(
      jobWorkInvoices: [
        jobWorkInvoice(id: 'old', createdAt: DateTime(2026, 11, 30)),
        jobWorkInvoice(id: 'in', createdAt: DateTime(2026, 12, 5)),
      ],
      salesInvoices: const [],
      payments: [payment(id: 'late', date: DateTime(2026, 12, 24))],
    );

    final period = CustomerLedgerEntries.inRange(
      entries: entries,
      fromDate: DateTime(2026, 12, 1),
      toDate: DateTime(2026, 12, 23),
    );

    expect(period, hasLength(1));
    expect(period.single.date, DateTime(2026, 12, 5));
  });
}
