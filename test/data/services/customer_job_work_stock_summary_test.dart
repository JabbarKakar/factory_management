import 'package:factory_management/data/services/customer_job_work_stock_summary.dart';
import 'package:factory_management/domain/entities/job_work_collection.dart';
import 'package:factory_management/domain/entities/job_work_load.dart';
import 'package:factory_management/domain/entities/job_work_order.dart';
import 'package:factory_management/domain/entities/job_work_output.dart';
import 'package:factory_management/domain/entities/stock_output.dart';
import 'package:factory_management/domain/enums/customer_enums.dart';
import 'package:factory_management/domain/enums/job_work_collection_enums.dart';
import 'package:factory_management/domain/enums/job_work_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  JobWorkOrder order({
    required String id,
    JobWorkStatus status = JobWorkStatus.inCutting,
  }) {
    return JobWorkOrder(
      id: id,
      jobWorkNumber: 'JW-$id',
      factoryId: 'factory-1',
      customerId: 'cust-1',
      customerName: 'Basir',
      status: status,
      receivedDate: DateTime(2026, 1, 1),
      marbleVariety: 'White',
      blockCount: 1,
      totalTons: 10,
      cuttingStrategy: CuttingStrategy.bridgeSaw,
      targetProduct: TargetProduct.tiles,
      thickness: '18mm',
      finish: FinishType.polished,
      pricingModel: PricingModel.perSqFt,
      agreedRate: 50,
      advanceReceived: 0,
      balanceDue: 0,
      paymentTerms: PaymentTerms.cash,
      createdAt: DateTime(2026, 1, 1),
    );
  }

  JobWorkLoad load({
    required String id,
    required String jobWorkId,
    required List<StockOutput> small,
    List<StockOutput> large = const [],
    JobWorkStatus status = JobWorkStatus.ready,
  }) {
    return JobWorkLoad(
      id: id,
      jobWorkId: jobWorkId,
      jobWorkNumber: 'JW-$jobWorkId',
      loadNumber: 'L-$id',
      loadSequence: 1,
      factoryId: 'factory-1',
      customerId: 'cust-1',
      customerName: 'Basir',
      status: status,
      marbleVariety: 'White',
      blockCount: 1,
      totalTons: 10,
      cuttingStrategy: CuttingStrategy.bridgeSaw,
      targetProduct: TargetProduct.tiles,
      thickness: '18mm',
      finish: FinishType.polished,
      pricingModel: PricingModel.perSqFt,
      receivedDate: DateTime(2026, 1, 1),
      agreedRate: 50,
      advanceReceived: 0,
      balanceDue: 0,
      paymentTerms: PaymentTerms.cash,
      createdAt: DateTime(2026, 1, 1),
      output: JobWorkOutput(smallStockOutputs: small, largeStockOutputs: large),
    );
  }

  JobWorkCollection collection({
    required String id,
    required String jobWorkId,
    required String loadId,
    required List<JobWorkCollectionLineItem> lineItems,
  }) {
    return JobWorkCollection(
      id: id,
      collectionNumber: 'JC-$id',
      factoryId: 'factory-1',
      jobWorkOrderId: jobWorkId,
      jobWorkNumber: 'JW-$jobWorkId',
      loadId: loadId,
      customerId: 'cust-1',
      customerName: 'Basir',
      collectedAt: DateTime(2026, 7, 1),
      status: JobWorkCollectionStatus.collected,
      lineItems: lineItems,
      createdAt: DateTime(2026, 7, 1),
    );
  }

  test('rolls up the same size across job works and loads for all time', () {
    final summary = CustomerJobWorkStockSummary.build(
      orders: [
        order(id: 'jw-1'),
        order(id: 'jw-2'),
      ],
      loads: [
        load(
          id: 'load-1',
          jobWorkId: 'jw-1',
          small: const [StockOutput(size: '4x12', pieces: 100, squareFeet: 80)],
        ),
        load(
          id: 'load-2',
          jobWorkId: 'jw-2',
          small: const [StockOutput(size: '4x12', pieces: 50, squareFeet: 40)],
          large: const [StockOutput(size: '12x24', pieces: 20, squareFeet: 40)],
        ),
      ],
      collections: [
        collection(
          id: 'c1',
          jobWorkId: 'jw-1',
          loadId: 'load-1',
          lineItems: const [
            JobWorkCollectionLineItem(size: '4x12', pieces: 40, squareFeet: 32),
          ],
        ),
      ],
    );

    expect(summary.jobWorkCount, 2);
    expect(summary.loadCount, 2);
    expect(summary.smallSizes, hasLength(1));
    expect(summary.smallSizes.single.size, '4x12');
    expect(summary.smallSizes.single.totalPieces, 150);
    expect(summary.smallSizes.single.collectedPieces, 40);
    expect(summary.smallSizes.single.remainingPieces, 110);
    expect(summary.smallSizes.single.totalSquareFeet, 120);
    expect(summary.smallSizes.single.collectedSquareFeet, 32);
    expect(summary.smallSizes.single.remainingSquareFeet, 88);
    expect(summary.largeSizes.single.size, '12x24');
    expect(summary.largeSizes.single.totalPieces, 20);
    expect(summary.totals.totalPieces, 170);
    expect(summary.totals.remainingPieces, 130);
  });

  test('ignores cancelled job works and cancelled loads', () {
    final summary = CustomerJobWorkStockSummary.build(
      orders: [
        order(id: 'jw-1'),
        order(id: 'jw-x', status: JobWorkStatus.cancelled),
      ],
      loads: [
        load(
          id: 'load-1',
          jobWorkId: 'jw-1',
          small: const [StockOutput(size: '6x24', pieces: 10, squareFeet: 20)],
        ),
        load(
          id: 'load-x',
          jobWorkId: 'jw-1',
          status: JobWorkStatus.cancelled,
          small: const [StockOutput(size: '6x24', pieces: 99, squareFeet: 99)],
        ),
        load(
          id: 'load-cancelled-order',
          jobWorkId: 'jw-x',
          small: const [StockOutput(size: '6x24', pieces: 50, squareFeet: 50)],
        ),
      ],
      collections: const [],
    );

    expect(summary.jobWorkCount, 1);
    expect(summary.loadCount, 1);
    expect(summary.smallSizes.single.totalPieces, 10);
  });
}
