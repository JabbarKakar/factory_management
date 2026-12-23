import 'package:factory_management/data/services/customer_balance_calculator.dart';
import 'package:factory_management/domain/entities/customer.dart';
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

void main() {
  final testCustomer = Customer(
    id: 'cust-1',
    factoryId: 'factory-1',
    customerType: CustomerType.individual,
    name: 'Hussain',
    phone: '1234567890',
    serviceType: CustomerServiceType.jobWork,
    category: CustomerCategory.retail,
    paymentTerms: PaymentTerms.cash,
    creditLimit: 0,
    balance: 50000,
    openingBalance: 0,
    nextDueDate: DateTime.now().add(const Duration(days: 2)),
    createdAt: DateTime.now(),
  );

  group('CustomerBalanceCalculator', () {
    test(
      'returns \$0 due balance and paidUp status when all collections are empty (e.g. deleted)',
      () {
        final summary = CustomerBalanceCalculator.calculateCustomerSummary(
          customer: testCustomer,
          salesOrders: const [],
          salesInvoices: const [],
          jobWorkOrders: const [],
          jobWorkLoads: const [],
          jobWorkInvoices: const [],
          payments: const [],
        );

        expect(summary.customerId, 'cust-1');
        expect(summary.totalRevenue, 0.0);
        expect(summary.totalPaid, 0.0);
        expect(summary.totalDue, 0.0);
        expect(summary.balanceStatus, CustomerBalanceStatus.paidUp);
        expect(summary.nextDueDate, isNull);
        expect(summary.jobWorkOrderCount, 0);
        expect(summary.salesOrderCount, 0);
      },
    );

    test(
      'correctly calculates Job Work revenue, paid, and remaining due matching Job Work screen',
      () {
        final now = DateTime.now();
        final dueDate = now.add(const Duration(days: 3));

        final order = JobWorkOrder(
          id: 'jw-1',
          factoryId: 'factory-1',
          jobWorkNumber: 'JW-001',
          customerId: 'cust-1',
          customerName: 'Hussain',
          status: JobWorkStatus.inCutting,
          marbleVariety: 'White',
          blockCount: 1,
          totalTons: 10,
          cuttingStrategy: CuttingStrategy.bridgeSaw,
          targetProduct: TargetProduct.tiles,
          thickness: '18mm',
          finish: FinishType.polished,
          pricingModel: PricingModel.perSqFt,
          receivedDate: now,
          agreedRate: 100,
          finalCuttingCharges: 1000,
          advanceReceived: 200,
          balanceDue: 800,
          paymentTerms: PaymentTerms.cash,
          paymentDueDate: dueDate,
          createdAt: now,
        );

        final load = JobWorkLoad(
          id: 'load-1',
          jobWorkId: 'jw-1',
          jobWorkNumber: 'JW-001',
          loadNumber: '1',
          loadSequence: 1,
          factoryId: 'factory-1',
          customerId: 'cust-1',
          customerName: 'Hussain',
          status: JobWorkStatus.inCutting,
          marbleVariety: 'White',
          blockCount: 1,
          totalTons: 10,
          cuttingStrategy: CuttingStrategy.bridgeSaw,
          targetProduct: TargetProduct.tiles,
          thickness: '18mm',
          finish: FinishType.polished,
          pricingModel: PricingModel.perSqFt,
          receivedDate: now,
          agreedRate: 100,
          finalCuttingCharges: 1000,
          advanceReceived: 200,
          balanceDue: 800,
          paymentTerms: PaymentTerms.cash,
          paymentDueDate: dueDate,
          createdAt: now,
        );

        final summary = CustomerBalanceCalculator.calculateCustomerSummary(
          customer: testCustomer,
          salesOrders: const [],
          salesInvoices: const [],
          jobWorkOrders: [order],
          jobWorkLoads: [load],
          jobWorkInvoices: const [],
          payments: const [],
        );

        expect(summary.totalRevenue, 1000.0);
        expect(summary.totalPaid, 200.0);
        expect(summary.orderPaid, 200.0);
        expect(summary.orderDue, 800.0);
        expect(summary.jobWorkRevenue, 1000.0);
        expect(summary.jobWorkPaid, 200.0);
        expect(summary.jobWorkDue, 800.0);
        expect(summary.salesRevenue, 0.0);
        expect(summary.totalDue, 800.0);
        expect(summary.balanceStatus, CustomerBalanceStatus.dueSoon);
        expect(summary.nextDueDate, dueDate);
        expect(summary.jobWorkOrderCount, 1);
      },
    );

    test('sales rollup prefers order invoice and skips grand double-count', () {
      final now = DateTime.now();
      final order = SalesOrder(
        id: 'o1',
        orderNumber: 'ORD-1',
        factoryId: 'factory-1',
        customerId: 'cust-1',
        customerName: 'Hussain',
        status: SalesOrderStatus.invoiced,
        orderDate: now,
        orderSource: SalesOrderSource.walkIn,
        lineItems: const [],
        subtotal: 1000,
        orderDiscount: 0,
        tax: 0,
        grandTotal: 1000,
        paymentTerms: PaymentTerms.cash,
        advanceReceived: 100,
        balanceDue: 900,
        createdAt: now,
        agreementId: 'sa-1',
        agreementNumber: 'SA-1',
      );
      final orderInvoice = SalesInvoice(
        id: 'inv-1',
        invoiceNumber: 'INV-1',
        factoryId: 'factory-1',
        agreementId: 'sa-1',
        agreementNumber: 'SA-1',
        salesOrderId: 'o1',
        orderNumber: 'ORD-1',
        customerId: 'cust-1',
        customerName: 'Hussain',
        lineItems: const [],
        totalAmount: 1000,
        paidAmount: 400,
        dueAmount: 600,
        status: InvoiceStatus.partial,
        createdAt: now,
      );
      final grand = SalesInvoice(
        id: 'grand-1',
        invoiceNumber: 'INV-G',
        factoryId: 'factory-1',
        agreementId: 'sa-1',
        agreementNumber: 'SA-1',
        salesOrderId: '',
        orderNumber: '',
        customerId: 'cust-1',
        customerName: 'Hussain',
        lineItems: const [],
        totalAmount: 1000,
        paidAmount: 400,
        dueAmount: 600,
        status: InvoiceStatus.partial,
        createdAt: now,
      );

      final summary = CustomerBalanceCalculator.calculateCustomerSummary(
        customer: testCustomer,
        salesOrders: [order],
        salesInvoices: [orderInvoice, grand],
        jobWorkOrders: const [],
        jobWorkLoads: const [],
        jobWorkInvoices: const [],
        payments: const [],
      );

      expect(summary.totalRevenue, 1000.0);
      expect(summary.totalPaid, 400.0);
      expect(summary.totalDue, 600.0);
      expect(summary.salesOrderCount, 1);
    });

    test(
      'hybrid customer combines sales and Job Work without double-counting',
      () {
        final now = DateTime.now();
        final hybrid = testCustomer.copyWith(
          serviceType: CustomerServiceType.both,
        );
        final job = JobWorkOrder(
          id: 'jw-hybrid',
          factoryId: 'factory-1',
          jobWorkNumber: 'JW-H',
          customerId: 'cust-1',
          customerName: 'Hussain',
          status: JobWorkStatus.ready,
          marbleVariety: 'White',
          blockCount: 1,
          totalTons: 1,
          cuttingStrategy: CuttingStrategy.bridgeSaw,
          targetProduct: TargetProduct.tiles,
          thickness: '18mm',
          finish: FinishType.polished,
          pricingModel: PricingModel.perSqFt,
          receivedDate: now,
          agreedRate: 1,
          finalCuttingCharges: 1000,
          advanceReceived: 400,
          balanceDue: 600,
          paymentTerms: PaymentTerms.cash,
          createdAt: now,
        );
        final sale = SalesOrder(
          id: 'sale-hybrid',
          orderNumber: 'SO-H',
          factoryId: 'factory-1',
          customerId: 'cust-1',
          customerName: 'Hussain',
          status: SalesOrderStatus.received,
          orderDate: now,
          orderSource: SalesOrderSource.walkIn,
          lineItems: const [],
          subtotal: 500,
          orderDiscount: 0,
          tax: 0,
          grandTotal: 500,
          paymentTerms: PaymentTerms.cash,
          advanceReceived: 100,
          balanceDue: 400,
          createdAt: now,
        );

        final summary = CustomerBalanceCalculator.calculateCustomerSummary(
          customer: hybrid,
          salesOrders: [sale],
          salesInvoices: const [],
          jobWorkOrders: [job],
          jobWorkLoads: const [],
          jobWorkInvoices: const [],
          payments: const [],
        );

        expect(summary.totalRevenue, 1500);
        expect(summary.totalPaid, 500);
        expect(summary.orderPaid, 500);
        expect(summary.orderDue, 1000);
        expect(summary.jobWorkRevenue, 1000);
        expect(summary.jobWorkPaid, 400);
        expect(summary.jobWorkDue, 600);
        expect(summary.salesRevenue, 500);
        expect(summary.salesPaid, 100);
        expect(summary.salesDue, 400);
        expect(summary.totalDue, 1000);
        expect(summary.jobWorkOrderCount, 1);
        expect(summary.salesOrderCount, 1);
      },
    );

    test(
      'overpay cash is customer credit even when invoice applied equals charges',
      () {
        final now = DateTime.now();
        final order = JobWorkOrder(
          id: 'jw-overpay',
          factoryId: 'factory-1',
          jobWorkNumber: 'JW-O',
          customerId: 'cust-1',
          customerName: 'Hussain',
          status: JobWorkStatus.ready,
          marbleVariety: 'White',
          blockCount: 1,
          totalTons: 1,
          cuttingStrategy: CuttingStrategy.bridgeSaw,
          targetProduct: TargetProduct.tiles,
          thickness: '18mm',
          finish: FinishType.polished,
          pricingModel: PricingModel.perSqFt,
          receivedDate: now,
          agreedRate: 1,
          finalCuttingCharges: 200000,
          advanceReceived: 0,
          balanceDue: 0,
          paymentTerms: PaymentTerms.cash,
          createdAt: now,
        );
        final load = JobWorkLoad(
          id: 'load-overpay',
          jobWorkId: 'jw-overpay',
          jobWorkNumber: 'JW-O',
          loadNumber: '1',
          loadSequence: 1,
          factoryId: 'factory-1',
          customerId: 'cust-1',
          customerName: 'Hussain',
          status: JobWorkStatus.ready,
          marbleVariety: 'White',
          blockCount: 1,
          totalTons: 1,
          cuttingStrategy: CuttingStrategy.bridgeSaw,
          targetProduct: TargetProduct.tiles,
          thickness: '18mm',
          finish: FinishType.polished,
          pricingModel: PricingModel.perSqFt,
          receivedDate: now,
          agreedRate: 1,
          finalCuttingCharges: 200000,
          advanceReceived: 0,
          balanceDue: 0,
          paymentTerms: PaymentTerms.cash,
          createdAt: now,
        );
        final payment = Payment(
          id: 'pay-overpay',
          factoryId: 'factory-1',
          customerId: 'cust-1',
          customerName: 'Hussain',
          invoiceId: 'inv-overpay',
          invoiceType: InvoiceType.jobWork,
          invoiceNumber: 'INV-O',
          amount: 300000,
          appliedAmount: 200000,
          method: PaymentMethod.cash,
          paymentDate: now,
          createdAt: now,
          orderId: 'jw-overpay',
          loadId: 'load-overpay',
        );

        final summary = CustomerBalanceCalculator.calculateCustomerSummary(
          customer: testCustomer,
          salesOrders: const [],
          salesInvoices: const [],
          jobWorkOrders: [order],
          jobWorkLoads: [load],
          jobWorkInvoices: const [],
          payments: [payment],
        );

        expect(summary.totalRevenue, 200000);
        expect(summary.totalPaid, 300000);
        expect(summary.orderPaid, 300000);
        expect(summary.orderDue, 0);
        expect(summary.jobWorkPaid, 300000);
        expect(summary.jobWorkDue, 0);
        expect(summary.totalDue, 0);
        expect(summary.unallocatedCredit, 100000);
        expect(summary.balanceStatus, CustomerBalanceStatus.inCredit);
      },
    );

    test('job work advance does not reduce opening balance', () {
      final now = DateTime.now();
      final customer = testCustomer.copyWith(
        openingBalance: 250000,
        balance: 250000,
      );
      final order = JobWorkOrder(
        id: 'jw-ob',
        factoryId: 'factory-1',
        jobWorkNumber: 'JW-OB',
        customerId: 'cust-1',
        customerName: 'Hussain',
        status: JobWorkStatus.agreed,
        marbleVariety: 'White',
        blockCount: 1,
        totalTons: 1,
        cuttingStrategy: CuttingStrategy.bridgeSaw,
        targetProduct: TargetProduct.tiles,
        thickness: '18mm',
        finish: FinishType.polished,
        pricingModel: PricingModel.perSqFt,
        receivedDate: now,
        agreedRate: 1,
        finalCuttingCharges: 0,
        advanceReceived: 100000,
        balanceDue: 0,
        paymentTerms: PaymentTerms.cash,
        createdAt: now,
      );
      final advance = Payment(
        id: 'advance_job_jw-ob',
        factoryId: 'factory-1',
        customerId: 'cust-1',
        customerName: 'Hussain',
        invoiceId: '',
        invoiceType: InvoiceType.jobWork,
        invoiceNumber: 'JW-OB',
        amount: 100000,
        method: PaymentMethod.cash,
        paymentDate: now,
        createdAt: now,
        isAdvance: true,
        orderId: 'jw-ob',
      );

      final summary = CustomerBalanceCalculator.calculateCustomerSummary(
        customer: customer,
        salesOrders: const [],
        salesInvoices: const [],
        jobWorkOrders: [order],
        jobWorkLoads: const [],
        jobWorkInvoices: const [],
        payments: [advance],
      );

      expect(summary.openingBalance, 250000);
      expect(summary.openingBalanceRemaining, 250000);
      expect(summary.totalDue, 250000);
    });

    test('opening balance payment reduces only opening remaining', () {
      final now = DateTime.now();
      final customer = testCustomer.copyWith(
        openingBalance: 250000,
        balance: 250000,
      );
      final payment = Payment(
        id: 'ob-pay-1',
        factoryId: 'factory-1',
        customerId: 'cust-1',
        customerName: 'Hussain',
        invoiceId: 'cust-1',
        invoiceType: InvoiceType.openingBalance,
        invoiceNumber: 'Opening Balance',
        amount: 50000,
        method: PaymentMethod.cash,
        paymentDate: now,
        createdAt: now,
      );

      final summary = CustomerBalanceCalculator.calculateCustomerSummary(
        customer: customer,
        salesOrders: const [],
        salesInvoices: const [],
        jobWorkOrders: const [],
        jobWorkLoads: const [],
        jobWorkInvoices: const [],
        payments: [payment],
      );

      expect(summary.openingBalancePaid, 50000);
      expect(summary.openingBalanceRemaining, 200000);
      expect(summary.orderPaid, 0);
      expect(summary.orderDue, 0);
      expect(summary.totalDue, 200000);
      expect(summary.totalPaid, 50000);
    });
  });
}
