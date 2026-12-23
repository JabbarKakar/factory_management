import 'dart:math' as math;

import '../../core/constants/job_work_sizes.dart';
import '../../domain/entities/job_work_collection.dart';
import '../../domain/entities/job_work_load.dart';
import '../../domain/entities/job_work_order.dart';
import '../../domain/entities/stock_output.dart';
import '../../domain/enums/job_work_enums.dart';
import 'job_work_collection_quantity_helper.dart';

class CustomerJobWorkSizeRow {
  const CustomerJobWorkSizeRow({
    required this.size,
    required this.totalPieces,
    required this.collectedPieces,
    required this.remainingPieces,
    required this.totalSquareFeet,
    required this.collectedSquareFeet,
    required this.remainingSquareFeet,
  });

  final String size;
  final int totalPieces;
  final int collectedPieces;
  final int remainingPieces;
  final double totalSquareFeet;
  final double collectedSquareFeet;
  final double remainingSquareFeet;
}

class CustomerJobWorkStockSummary {
  const CustomerJobWorkStockSummary({
    required this.jobWorkCount,
    required this.loadCount,
    required this.smallSizes,
    required this.largeSizes,
    required this.otherSizes,
    required this.totals,
  });

  final int jobWorkCount;
  final int loadCount;
  final List<CustomerJobWorkSizeRow> smallSizes;
  final List<CustomerJobWorkSizeRow> largeSizes;
  final List<CustomerJobWorkSizeRow> otherSizes;
  final CustomerJobWorkSizeRow totals;

  bool get hasProduction =>
      smallSizes.isNotEmpty || largeSizes.isNotEmpty || otherSizes.isNotEmpty;

  static CustomerJobWorkStockSummary build({
    required List<JobWorkOrder> orders,
    required List<JobWorkLoad> loads,
    required List<JobWorkCollection> collections,
  }) {
    final activeOrders = orders
        .where((order) => order.status != JobWorkStatus.cancelled)
        .toList();
    final activeOrderIds = activeOrders.map((order) => order.id).toSet();
    final activeLoads = loads
        .where(
          (load) =>
              !load.isVirtual &&
              load.status != JobWorkStatus.cancelled &&
              activeOrderIds.contains(load.jobWorkId),
        )
        .toList();

    final produced = <StockOutput>[];
    final ordersWithLoads = activeLoads.map((load) => load.jobWorkId).toSet();
    for (final load in activeLoads) {
      produced.addAll(
        JobWorkCollectionQuantityHelper.producedStockForLoad(load),
      );
    }
    for (final order in activeOrders) {
      if (ordersWithLoads.contains(order.id)) continue;
      produced.addAll(JobWorkCollectionQuantityHelper.producedStock(order));
    }

    final merged = _mergeBySize(produced);
    final scopedCollections = collections
        .where(
          (collection) =>
              activeOrderIds.contains(collection.jobWorkOrderId) &&
              JobWorkCollectionQuantityHelper.counts(collection),
        )
        .toList();

    final rows = <CustomerJobWorkSizeRow>[];
    for (final size in JobWorkSizes.sortForDisplay(merged.keys)) {
      final stock = merged[size]!;
      final collectedPieces =
          JobWorkCollectionQuantityHelper.collectedPiecesForSize(
            size,
            scopedCollections,
          );
      final collectedSquareFeet =
          JobWorkCollectionQuantityHelper.collectedSquareFeetForSize(
            size,
            scopedCollections,
          );
      final remainingPieces = math.max(0, stock.pieces - collectedPieces);
      final remainingSquareFeet =
          JobWorkCollectionQuantityHelper.normalizeRemainingSquareFeet(
            remainingPieces: remainingPieces,
            rawSquareFeet: stock.squareFeet - collectedSquareFeet,
          );
      rows.add(
        CustomerJobWorkSizeRow(
          size: size,
          totalPieces: stock.pieces,
          collectedPieces: collectedPieces,
          remainingPieces: remainingPieces,
          totalSquareFeet: stock.squareFeet,
          collectedSquareFeet: collectedSquareFeet,
          remainingSquareFeet: remainingSquareFeet,
        ),
      );
    }

    return CustomerJobWorkStockSummary(
      jobWorkCount: activeOrders.length,
      loadCount: activeLoads.length,
      smallSizes: rows.where((row) => JobWorkSizes.isSmall(row.size)).toList(),
      largeSizes: rows.where((row) => JobWorkSizes.isLarge(row.size)).toList(),
      otherSizes: rows
          .where(
            (row) =>
                !JobWorkSizes.isSmall(row.size) &&
                !JobWorkSizes.isLarge(row.size),
          )
          .toList(),
      totals: _sumRows(rows),
    );
  }

  static Map<String, StockOutput> _mergeBySize(List<StockOutput> outputs) {
    final bySize = <String, StockOutput>{};
    for (final output in outputs) {
      if (!output.hasProduction && output.squareFeet <= 0) continue;
      final existing = bySize[output.size];
      if (existing == null) {
        bySize[output.size] = output;
        continue;
      }
      bySize[output.size] = existing.copyWith(
        pieces: existing.pieces + output.pieces,
        squareFeet: existing.squareFeet + output.squareFeet,
        amount: existing.amount + output.amount,
      );
    }
    return bySize;
  }

  static CustomerJobWorkSizeRow _sumRows(List<CustomerJobWorkSizeRow> rows) {
    var totalPieces = 0;
    var collectedPieces = 0;
    var remainingPieces = 0;
    var totalSquareFeet = 0.0;
    var collectedSquareFeet = 0.0;
    var remainingSquareFeet = 0.0;
    for (final row in rows) {
      totalPieces += row.totalPieces;
      collectedPieces += row.collectedPieces;
      remainingPieces += row.remainingPieces;
      totalSquareFeet += row.totalSquareFeet;
      collectedSquareFeet += row.collectedSquareFeet;
      remainingSquareFeet += row.remainingSquareFeet;
    }
    return CustomerJobWorkSizeRow(
      size: '',
      totalPieces: totalPieces,
      collectedPieces: collectedPieces,
      remainingPieces: remainingPieces,
      totalSquareFeet: totalSquareFeet,
      collectedSquareFeet: collectedSquareFeet,
      remainingSquareFeet: remainingSquareFeet,
    );
  }
}
