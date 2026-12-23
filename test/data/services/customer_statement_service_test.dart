import 'package:factory_management/core/constants/app_strings.dart';
import 'package:factory_management/data/repositories/customer_repository.dart';
import 'package:factory_management/data/repositories/job_work_invoice_repository.dart';
import 'package:factory_management/data/repositories/job_work_load_repository.dart';
import 'package:factory_management/data/repositories/job_work_repository.dart';
import 'package:factory_management/data/repositories/payment_repository.dart';
import 'package:factory_management/data/repositories/sales_invoice_repository.dart';
import 'package:factory_management/data/repositories/sales_order_repository.dart';
import 'package:factory_management/data/services/customer_balance_calculator.dart';
import 'package:factory_management/data/services/customer_statement_service.dart';
import 'package:factory_management/domain/entities/customer.dart';
import 'package:factory_management/domain/entities/job_work_invoice.dart';
import 'package:factory_management/domain/entities/job_work_load.dart';
import 'package:factory_management/domain/entities/job_work_order.dart';
import 'package:factory_management/domain/entities/payment.dart';
import 'package:factory_management/domain/entities/sales_invoice.dart';
import 'package:factory_management/domain/entities/sales_order.dart';
import 'package:factory_management/domain/enums/customer_enums.dart';
import 'package:factory_management/domain/enums/invoice_enums.dart';
import 'package:factory_management/domain/enums/job_work_enums.dart';
import 'package:factory_management/domain/enums/sales_enums.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCustomerRepository implements CustomerRepository {
  Customer? customer;

  @override
  Future<Customer?> getCustomer(String id) async => customer;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeJobWorkInvoiceRepository implements JobWorkInvoiceRepository {
  List<JobWorkInvoice> invoices = [];

  @override
  Future<List<JobWorkInvoice>> getInvoicesForCustomer({
    required String factoryId,
    required String customerId,
  }) async => invoices;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSalesInvoiceRepository implements SalesInvoiceRepository {
  List<SalesInvoice> invoices = [];

  @override
  Future<List<SalesInvoice>> getInvoicesForCustomer({
    required String factoryId,
    required String customerId,
  }) async => invoices;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePaymentRepository implements PaymentRepository {
  List<Payment> payments = [];

  @override
  Future<List<Payment>> getPaymentsForCustomer({
    required String factoryId,
    required String customerId,
  }) async => payments;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeJobWorkRepository implements JobWorkRepository {
  List<JobWorkOrder> orders = [];

  @override
  Future<List<JobWorkOrder>> getOrdersForCustomer({
    required String factoryId,
    required String customerId,
  }) async => orders;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeJobWorkLoadRepository implements JobWorkLoadRepository {
  List<JobWorkLoad> loads = [];

  @override
  Future<List<JobWorkLoad>> getLoadsForCustomer({
    required String factoryId,
    required String customerId,
  }) async => loads;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSalesOrderRepository implements SalesOrderRepository {
  List<SalesOrder> orders = [];

  @override
  Future<List<SalesOrder>> getSalesOrdersForCustomer({
    required String factoryId,
    required String customerId,
  }) async => orders;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const factoryId = 'factory-1';
  const customerId = 'cust-basir';

  late _FakeCustomerRepository customerRepo;
  late _FakeJobWorkInvoiceRepository jobWorkInvoiceRepo;
  late _FakeSalesInvoiceRepository salesInvoiceRepo;
  late _FakePaymentRepository paymentRepo;
  late _FakeJobWorkRepository jobWorkRepo;
  late _FakeJobWorkLoadRepository loadRepo;
  late _FakeSalesOrderRepository salesOrderRepo;
  late CustomerStatementService service;

  final customer = Customer(
    id: customerId,
    factoryId: factoryId,
    customerType: CustomerType.individual,
    name: 'Basir',
    phone: '03001234567',
    serviceType: CustomerServiceType.both,
    category: CustomerCategory.retail,
    paymentTerms: PaymentTerms.cash,
    creditLimit: 0,
    balance: 0,
    openingBalance: 350000,
    createdAt: DateTime(2026, 1, 1),
  );

  JobWorkOrder jobWorkOrder({
    required DateTime receivedDate,
    double charges = 164324,
  }) {
    return JobWorkOrder(
      id: 'jw-1',
      factoryId: factoryId,
      jobWorkNumber: 'JW-2026-0008',
      customerId: customerId,
      customerName: 'Basir',
      status: JobWorkStatus.inCutting,
      marbleVariety: 'White',
      blockCount: 1,
      totalTons: 10,
      cuttingStrategy: CuttingStrategy.bridgeSaw,
      targetProduct: TargetProduct.tiles,
      thickness: '18mm',
      finish: FinishType.polished,
      pricingModel: PricingModel.perSqFt,
      receivedDate: receivedDate,
      agreedRate: 100,
      finalCuttingCharges: charges,
      advanceReceived: 150000,
      balanceDue: charges - 150000,
      paymentTerms: PaymentTerms.cash,
      createdAt: receivedDate,
    );
  }

  JobWorkLoad jobWorkLoad({
    required DateTime receivedDate,
    double charges = 164324,
    String? invoiceId,
  }) {
    return JobWorkLoad(
      id: 'load-1',
      jobWorkId: 'jw-1',
      jobWorkNumber: 'JW-2026-0008',
      loadNumber: 'JWL-2026-0008',
      loadSequence: 1,
      factoryId: factoryId,
      customerId: customerId,
      customerName: 'Basir',
      status: JobWorkStatus.inCutting,
      marbleVariety: 'White',
      blockCount: 1,
      totalTons: 10,
      cuttingStrategy: CuttingStrategy.bridgeSaw,
      targetProduct: TargetProduct.tiles,
      thickness: '18mm',
      finish: FinishType.polished,
      pricingModel: PricingModel.perSqFt,
      receivedDate: receivedDate,
      agreedRate: 100,
      finalCuttingCharges: charges,
      advanceReceived: 150000,
      balanceDue: charges - 150000,
      paymentTerms: PaymentTerms.cash,
      createdAt: receivedDate,
      invoiceId: invoiceId,
    );
  }

  SalesOrder salesOrder({
    required DateTime orderDate,
    double grandTotal = 25000,
    String? invoiceId,
    String? agreementId,
  }) {
    return SalesOrder(
      id: 'so-1',
      orderNumber: 'ORD-2026-0001',
      factoryId: factoryId,
      customerId: customerId,
      customerName: 'Basir',
      status: SalesOrderStatus.delivered,
      orderDate: orderDate,
      orderSource: SalesOrderSource.walkIn,
      lineItems: const [],
      subtotal: grandTotal,
      orderDiscount: 0,
      tax: 0,
      grandTotal: grandTotal,
      paymentTerms: PaymentTerms.cash,
      advanceReceived: 25000,
      balanceDue: 0,
      createdAt: orderDate,
      invoiceId: invoiceId,
      agreementId: agreementId,
    );
  }

  Payment payment({
    required String id,
    required double amount,
    required DateTime date,
    required InvoiceType invoiceType,
    required String invoiceNumber,
  }) {
    return Payment(
      id: id,
      factoryId: factoryId,
      customerId: customerId,
      customerName: 'Basir',
      invoiceId: id,
      invoiceType: invoiceType,
      invoiceNumber: invoiceNumber,
      amount: amount,
      method: PaymentMethod.cash,
      paymentDate: date,
      createdAt: date,
    );
  }

  setUp(() {
    customerRepo = _FakeCustomerRepository()..customer = customer;
    jobWorkInvoiceRepo = _FakeJobWorkInvoiceRepository();
    salesInvoiceRepo = _FakeSalesInvoiceRepository();
    paymentRepo = _FakePaymentRepository();
    jobWorkRepo = _FakeJobWorkRepository();
    loadRepo = _FakeJobWorkLoadRepository();
    salesOrderRepo = _FakeSalesOrderRepository();
    service = CustomerStatementService(
      customerRepository: customerRepo,
      jobWorkInvoiceRepository: jobWorkInvoiceRepo,
      salesInvoiceRepository: salesInvoiceRepo,
      paymentRepository: paymentRepo,
      jobWorkRepository: jobWorkRepo,
      jobWorkLoadRepository: loadRepo,
      salesOrderRepository: salesOrderRepo,
    );
  });

  test(
    'includes uninvoiced job work and sales charges so closing matches customer due',
    () async {
      final received = DateTime(2026, 12, 10);
      jobWorkRepo.orders = [jobWorkOrder(receivedDate: received)];
      loadRepo.loads = [jobWorkLoad(receivedDate: received)];
      salesOrderRepo.orders = [salesOrder(orderDate: DateTime(2026, 12, 8))];
      paymentRepo.payments = [
        payment(
          id: 'ob-1',
          amount: 80000,
          date: DateTime(2026, 12, 5),
          invoiceType: InvoiceType.openingBalance,
          invoiceNumber: 'Opening Balance',
        ),
        payment(
          id: 'jw-pay',
          amount: 150000,
          date: DateTime(2026, 12, 12),
          invoiceType: InvoiceType.jobWork,
          invoiceNumber: 'JWL-2026-0008',
        ),
        payment(
          id: 'sales-pay',
          amount: 25000,
          date: DateTime(2026, 12, 15),
          invoiceType: InvoiceType.sales,
          invoiceNumber: 'ORD-2026-0001',
        ),
        payment(
          id: 'ob-2',
          amount: 70000,
          date: DateTime(2026, 12, 20),
          invoiceType: InvoiceType.openingBalance,
          invoiceNumber: 'Opening Balance',
        ),
      ];

      final statement = await service.buildStatement(
        customerId: customerId,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 23),
      );

      expect(statement, isNotNull);
      expect(statement!.openingBalance, 350000);
      expect(
        statement.lines
            .where((line) => line.debit > 0)
            .map((line) => line.debit),
        containsAll([25000, 164324]),
      );
      expect(
        statement.lines.any(
          (line) =>
              line.description == AppStrings.jobWorkCharges &&
              line.debit == 164324,
        ),
        isTrue,
      );
      expect(
        statement.lines.any(
          (line) =>
              line.description == AppStrings.salesCharges &&
              line.debit == 25000,
        ),
        isTrue,
      );
      expect(statement.closingBalance, 214324);

      final summary = CustomerBalanceCalculator.calculateCustomerSummary(
        customer: customer,
        salesOrders: salesOrderRepo.orders,
        salesInvoices: const [],
        jobWorkOrders: jobWorkRepo.orders,
        jobWorkLoads: loadRepo.loads,
        jobWorkInvoices: const [],
        payments: paymentRepo.payments,
      );
      expect(statement.closingBalance, summary.totalDue);
    },
  );

  test(
    'does not double-count a load invoice with the same load charges',
    () async {
      final received = DateTime(2026, 12, 10);
      jobWorkRepo.orders = [jobWorkOrder(receivedDate: received)];
      loadRepo.loads = [
        jobWorkLoad(receivedDate: received, invoiceId: 'jw-inv-1'),
      ];
      jobWorkInvoiceRepo.invoices = [
        JobWorkInvoice(
          id: 'jw-inv-1',
          invoiceNumber: 'JWI-1',
          factoryId: factoryId,
          jobWorkId: 'jw-1',
          jobWorkNumber: 'JW-2026-0008',
          loadId: 'load-1',
          loadNumber: 'JWL-2026-0008',
          customerId: customerId,
          customerName: 'Basir',
          lineItems: const [],
          totalAmount: 164324,
          paidAmount: 150000,
          dueAmount: 14324,
          status: InvoiceStatus.partial,
          createdAt: DateTime(2026, 12, 11),
        ),
      ];

      final statement = await service.buildStatement(
        customerId: customerId,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 23),
      );

      expect(statement, isNotNull);
      expect(statement!.lines.where((line) => line.debit > 0), hasLength(1));
      expect(statement.lines.single.debit, 164324);
      expect(statement.lines.single.description, AppStrings.invoiceTypeJobWork);
      expect(statement.closingBalance, 514324);
    },
  );

  test(
    'does not double-count a grand sales invoice when the order exists',
    () async {
      salesOrderRepo.orders = [
        salesOrder(orderDate: DateTime(2026, 12, 8), agreementId: 'sa-1'),
      ];
      salesInvoiceRepo.invoices = [
        SalesInvoice(
          id: 'grand-1',
          invoiceNumber: 'SI-G-1',
          factoryId: factoryId,
          agreementId: 'sa-1',
          agreementNumber: 'SA-1',
          salesOrderId: '',
          orderNumber: '',
          customerId: customerId,
          customerName: 'Basir',
          lineItems: const [],
          totalAmount: 25000,
          paidAmount: 25000,
          dueAmount: 0,
          status: InvoiceStatus.paid,
          createdAt: DateTime(2026, 12, 9),
        ),
      ];

      final statement = await service.buildStatement(
        customerId: customerId,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 23),
      );

      expect(statement, isNotNull);
      expect(statement!.lines.where((line) => line.debit > 0), hasLength(1));
      expect(statement.lines.single.debit, 25000);
      expect(statement.closingBalance, 375000);
    },
  );

  test(
    'pre-period charges and payments move the statement opening balance',
    () async {
      jobWorkRepo.orders = [jobWorkOrder(receivedDate: DateTime(2026, 11, 20))];
      loadRepo.loads = [jobWorkLoad(receivedDate: DateTime(2026, 11, 20))];
      paymentRepo.payments = [
        payment(
          id: 'ob-1',
          amount: 80000,
          date: DateTime(2026, 11, 22),
          invoiceType: InvoiceType.openingBalance,
          invoiceNumber: 'Opening Balance',
        ),
      ];

      final statement = await service.buildStatement(
        customerId: customerId,
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 23),
      );

      expect(statement, isNotNull);
      expect(statement!.openingBalance, 434324);
      expect(statement.lines, isEmpty);
      expect(statement.closingBalance, 434324);
    },
  );
}
