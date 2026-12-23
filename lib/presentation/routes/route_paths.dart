import '../../domain/enums/delivery_enums.dart';
import '../../domain/enums/equipment_enums.dart';
import '../../domain/enums/inventory_enums.dart';
import '../../domain/enums/job_work_enums.dart';
import '../../domain/enums/notification_enums.dart';
import '../../domain/enums/production_enums.dart';
import '../../domain/enums/quality_enums.dart';
import '../../domain/enums/raw_material_enums.dart';

abstract final class RoutePaths {
  static const String splash = '/';
  static const String login = '/login';
  static const String signUp = '/sign-up';
  static const String forgotPassword = '/forgot-password';
  static const String acceptInvite = '/invite/accept';
  static const String onboarding = '/onboarding';
  static const String factorySettings = '/settings/factory';
  static const String businessCard = '/settings/business-card';

  /// Debug-only diagnostics, surfaced from More in debug builds.
  static const String stockReconciliation = '/debug/stock-reconciliation';
  static String acceptInviteWithId(String inviteId) =>
      '$acceptInvite?id=$inviteId';
  static const String dashboard = '/dashboard';
  static const String jobWork = '/job-work';
  static const String jobWorkAdd = '/job-work/add';

  static String jobWorkList({JobWorkListStageFilter? filter}) {
    if (filter == null || filter == JobWorkListStageFilter.all) {
      return jobWork;
    }
    return '$jobWork?filter=${filter.name}';
  }

  static String jobWorkDetail(String id) => '/job-work/$id';

  static String jobWorkAllLoads(String id) => '/job-work/$id/all-loads';

  static String jobWorkEdit(String id) => '/job-work/$id/edit';

  static String jobWorkAddLoad(String id) => '/job-work/$id/loads/add';

  static String jobWorkEditLoad({
    required String jobWorkId,
    required String loadId,
  }) => '/job-work/$jobWorkId/loads/$loadId/edit';

  static String jobWorkLoadDetail({
    required String jobWorkId,
    required String loadId,
  }) => '/job-work/$jobWorkId/loads/$loadId';

  static String jobWorkRecordOutput(String id) => '/job-work/$id/record-output';

  static String jobWorkLoadRecordOutput({
    required String jobWorkId,
    required String loadId,
  }) => '/job-work/$jobWorkId/loads/$loadId/record-output';

  static String jobWorkCollectMaterial(String id) =>
      '/job-work/$id/collect-material';

  static String jobWorkLoadCollectMaterial({
    required String jobWorkId,
    required String loadId,
  }) => '/job-work/$jobWorkId/loads/$loadId/collect-material';

  static String jobWorkCollectionSlip(String collectionId) =>
      '/job-work/collections/$collectionId/slip';

  static String jobWorkInvoice(String jobWorkId) =>
      '/job-work/$jobWorkId/invoice';

  static String jobWorkGrandInvoice(
    String jobWorkId, {
    bool generateMissing = false,
  }) {
    final base = '/job-work/$jobWorkId/grand-invoice';
    if (!generateMissing) return base;
    return '$base?generate=1';
  }

  static String jobWorkLoadInvoice({
    required String jobWorkId,
    required String loadId,
  }) => '/job-work/$jobWorkId/loads/$loadId/invoice';

  static String recordPayment(String invoiceId) =>
      '/job-work/invoices/$invoiceId/payment';

  static String recordPaymentEdit(String invoiceId, String paymentId) =>
      '/job-work/invoices/$invoiceId/payment/$paymentId/edit';

  static String jobWorkInvoiceEdit(String invoiceId) =>
      '/job-work/invoices/$invoiceId/edit';
  static const String customers = '/customers';
  static const String customersAdd = '/customers/add';

  static String customerDetail(String id) => '/customers/$id';

  static String customerEdit(String id) => '/customers/$id/edit';

  static String customerStatement(String id) => '/customers/statement/$id';

  static String customerLedger(String id) => '/customers/ledger/$id';

  static String customerJobWorkSizes(String id) =>
      '/customers/job-work-sizes/$id';
  static const String sales = '/sales';
  static const String salesAdd = '/sales/add';

  /// Secondary flat order list (Agreement list remains primary).
  static const String salesOrders = '/sales/orders';

  static String salesList({String? filter}) {
    if (filter == null || filter.isEmpty) return sales;
    return '$sales?filter=$filter';
  }

  /// Agreement detail (Job Work container equivalent).
  static String salesDetail(String agreementId) => '/sales/$agreementId';

  static String salesAllOrders(String agreementId) =>
      '/sales/$agreementId/all-orders';

  static String salesEdit(String agreementId) => '/sales/$agreementId/edit';

  static String salesGrandInvoice(
    String agreementId, {
    bool generateMissing = false,
  }) {
    final path = '/sales/$agreementId/grand-invoice';
    if (!generateMissing) return path;
    return '$path?generate=1';
  }

  static String salesAddOrder(String agreementId) =>
      '/sales/$agreementId/orders/add';

  static String salesOrderDetail({
    required String agreementId,
    required String salesOrderId,
  }) => '/sales/$agreementId/orders/$salesOrderId';

  static String salesOrderEdit({
    required String agreementId,
    required String salesOrderId,
  }) => '/sales/$agreementId/orders/$salesOrderId/edit';

  static String salesInvoice({
    required String agreementId,
    required String salesOrderId,
  }) => '/sales/$agreementId/orders/$salesOrderId/invoice';

  /// Deep link by order id only (resolves Agreement parent).
  static String salesOrderLink(String salesOrderId) =>
      '/sales/order/$salesOrderId';

  static String salesRecordPayment(String invoiceId) =>
      '/sales/invoices/$invoiceId/payment';

  static String salesRecordPaymentEdit(String invoiceId, String paymentId) =>
      '/sales/invoices/$invoiceId/payment/$paymentId/edit';

  static String salesInvoiceEdit(String invoiceId) =>
      '/sales/invoices/$invoiceId/edit';
  static const String more = '/more';
  static const String accessDenied = '/access-denied';
  static const String accountDisabled = '/account-disabled';
  static const String team = '/settings/team';
  static const String notifications = '/notifications';
  static const String expenses = '/expenses';
  static const String expensesAdd = '/expenses/add';

  static String expensesAddForSupplier({
    required String supplierId,
    String? payeeName,
  }) {
    final query = <String, String>{'supplierId': supplierId};
    if (payeeName != null && payeeName.trim().isNotEmpty) {
      query['payee'] = payeeName.trim();
    }
    return Uri(path: expensesAdd, queryParameters: query).toString();
  }

  static String expenseDetail(String id) => '/expenses/$id';

  static String expenseEdit(String id) => '/expenses/$id/edit';
  static const String plReport = '/financial/pl';
  static const String reportsHub = '/financial/reports';
  static const String expenseSummary = '/financial/expense-summary';
  static const String suppliers = '/suppliers';
  static const String suppliersAdd = '/suppliers/add';

  static String supplierDetail(String id) => '/suppliers/$id';

  static String supplierEdit(String id) => '/suppliers/$id/edit';

  static String supplierStatement(String id) => '/suppliers/statement/$id';
  static const String rawMaterials = '/raw-materials';

  static String rawMaterialsList({RawMaterialListFilter? filter}) {
    if (filter == null || filter == RawMaterialListFilter.all) {
      return rawMaterials;
    }
    return '$rawMaterials?filter=${filter.name}';
  }

  static String rawMaterialDetail(String materialType) =>
      '/raw-materials/$materialType';

  static String rawMaterialStockIn(String materialType, {String? supplierId}) {
    final query = <String, String>{};
    if (supplierId != null && supplierId.isNotEmpty) {
      query['supplierId'] = supplierId;
    }
    return Uri(
      path: '/raw-materials/$materialType/stock-in',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  static String rawMaterialStockOut(String materialType) =>
      '/raw-materials/$materialType/stock-out';

  static String rawMaterialAdjustIn(String materialType) =>
      '/raw-materials/$materialType/adjust-in';

  static String rawMaterialAdjustOut(String materialType) =>
      '/raw-materials/$materialType/adjust-out';

  static String rawMaterialCorrectEntry(
    String materialType,
    String transactionId,
  ) => '/raw-materials/$materialType/correct/$transactionId';

  static const String production = '/production';
  static const String productionAdd = '/production/add';

  static String productionDetail(String id) => '/production/$id';

  static String productionEdit(String id) => '/production/$id/edit';

  static String productionList({ProductionListFilter? filter}) {
    if (filter == null || filter == ProductionListFilter.all) {
      return production;
    }
    return '$production?filter=${filter.name}';
  }

  static const String finishedGoods = '/finished-goods';

  static String finishedGoodsList({FinishedGoodsListFilter? filter}) {
    if (filter == null || filter == FinishedGoodsListFilter.all) {
      return finishedGoods;
    }
    return '$finishedGoods?filter=${filter.name}';
  }

  static String finishedGoodDetail(String id) => '/finished-goods/$id';

  static String finishedGoodAdjustIn(String id) =>
      '/finished-goods/$id/adjust-in';

  static String finishedGoodAdjustOut(String id) =>
      '/finished-goods/$id/adjust-out';

  static String finishedGoodCorrectEntry(String id, String transactionId) =>
      '/finished-goods/$id/correct/$transactionId';

  static const String employees = '/employees';
  static const String employeesAdd = '/employees/add';
  static const String attendance = '/attendance';

  static String employeeDetail(String id) => '/employees/$id';

  static String employeeEdit(String id) => '/employees/$id/edit';

  static String employeeLedgers(String id) => '/employees/$id/ledgers';

  static String employeeMonthLedger(String employeeId, String monthKey) =>
      '/employees/$employeeId/ledgers/$monthKey';

  static String attendanceForDate(DateTime date) {
    final key =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return '$attendance?date=$key';
  }

  static const String deliveries = '/deliveries';
  static const String deliveriesAdd = '/deliveries/add';

  static String deliveriesAddForOrder(String salesOrderId) =>
      '$deliveriesAdd?salesOrderId=$salesOrderId';

  static String deliveryDetail(String id) => '/deliveries/$id';

  static String deliveryChallan(String id) => '/deliveries/$id/challan';

  static String deliveryConfirm(String id) => '/deliveries/$id/confirm';

  static String deliveryEdit(String id) => '/deliveries/$id/edit';

  static String deliveriesList({DeliveryListFilter? filter}) {
    if (filter == null || filter == DeliveryListFilter.all) {
      return deliveries;
    }
    return '$deliveries?filter=${filter.name}';
  }

  static const String equipment = '/equipment';
  static const String equipmentAdd = '/equipment/add';

  static String equipmentDetail(String id) => '/equipment/$id';

  static String equipmentEdit(String id) => '/equipment/$id/edit';

  static String equipmentRecordMaintenance(String id) =>
      '/equipment/$id/maintenance';

  static String equipmentList({EquipmentListFilter? filter}) {
    if (filter == null || filter == EquipmentListFilter.all) {
      return equipment;
    }
    return '$equipment?filter=${filter.name}';
  }

  static const String qualityChecks = '/quality-checks';
  static const String qualityChecksAdd = '/quality-checks/add';

  static String qualityCheckDetail(String id) => '/quality-checks/$id';

  static String qualityCheckEdit(String id) => '/quality-checks/$id/edit';

  static String qualityChecksAddForReference({
    required QcReferenceType refType,
    required String referenceId,
  }) => '$qualityChecksAdd?refType=${refType.name}&referenceId=$referenceId';

  static String qualityChecksList({QcListFilter? filter}) {
    if (filter == null || filter == QcListFilter.all) {
      return qualityChecks;
    }
    return '$qualityChecks?filter=${filter.name}';
  }

  static String notificationsWithFilter(NotificationFilter filter) =>
      '$notifications?filter=${filter.name}';
}
