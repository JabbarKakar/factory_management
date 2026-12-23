import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../data/services/customer_job_work_stock_summary.dart';
import '../job_work/job_work_detail_section.dart';

class CustomerJobWorkSizesTable extends StatefulWidget {
  const CustomerJobWorkSizesTable({
    required this.title,
    required this.rows,
    super.key,
  });

  final String title;
  final List<CustomerJobWorkSizeRow> rows;

  @override
  State<CustomerJobWorkSizesTable> createState() =>
      _CustomerJobWorkSizesTableState();
}

class _CustomerJobWorkSizesTableState extends State<CustomerJobWorkSizesTable> {
  String? _selectedSize;

  @override
  Widget build(BuildContext context) {
    if (widget.rows.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final borderColor = theme.colorScheme.outline.withValues(alpha: 0.4);
    final headerStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w700,
      fontSize: 10,
      height: 1.2,
    );
    final cellStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w600,
    );
    final totals = _sum(widget.rows);
    final selectedColor = theme.colorScheme.primary.withValues(
      alpha: theme.brightness == Brightness.dark ? 0.28 : 0.14,
    );

    return JobWorkDetailSection(
      title: widget.title,
      icon: Icons.grid_view_outlined,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const minWidth = 640.0;
            final tableWidth = constraints.maxWidth < minWidth
                ? minWidth
                : constraints.maxWidth;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                child: Table(
                  border: TableBorder.all(color: borderColor, width: 1),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  columnWidths: const {
                    0: FlexColumnWidth(1.1),
                    1: FlexColumnWidth(1),
                    2: FlexColumnWidth(1),
                    3: FlexColumnWidth(1),
                    4: FlexColumnWidth(1.15),
                    5: FlexColumnWidth(1.15),
                    6: FlexColumnWidth(1.15),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.55),
                      ),
                      children: [
                        _cell(AppStrings.stockSize, headerStyle),
                        _cell(AppStrings.totalPiecesShort, headerStyle),
                        _cell(AppStrings.collectedPiecesShort, headerStyle),
                        _cell(AppStrings.remainingPiecesShort, headerStyle),
                        _cell(AppStrings.totalSquareFeetShort, headerStyle),
                        _cell(AppStrings.collectedSquareFeetShort, headerStyle),
                        _cell(AppStrings.remainingSquareFeetShort, headerStyle),
                      ],
                    ),
                    for (final row in widget.rows)
                      TableRow(
                        decoration: BoxDecoration(
                          color: _selectedSize == row.size
                              ? selectedColor
                              : null,
                        ),
                        children: [
                          _tappableCell(row.size, row.size, cellStyle),
                          _tappableCell(
                            row.size,
                            '${row.totalPieces}',
                            cellStyle,
                          ),
                          _tappableCell(
                            row.size,
                            '${row.collectedPieces}',
                            cellStyle,
                          ),
                          _tappableCell(
                            row.size,
                            '${row.remainingPieces}',
                            cellStyle?.copyWith(
                              color: row.remainingPieces > 0
                                  ? theme.colorScheme.primary
                                  : null,
                              fontWeight: _selectedSize == row.size
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                          _tappableCell(
                            row.size,
                            row.totalSquareFeet.toStringAsFixed(2),
                            cellStyle,
                          ),
                          _tappableCell(
                            row.size,
                            row.collectedSquareFeet.toStringAsFixed(2),
                            cellStyle,
                          ),
                          _tappableCell(
                            row.size,
                            row.remainingSquareFeet.toStringAsFixed(2),
                            cellStyle?.copyWith(
                              color: row.remainingSquareFeet > 0.001
                                  ? theme.colorScheme.primary
                                  : null,
                              fontWeight: _selectedSize == row.size
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    TableRow(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.35),
                      ),
                      children: [
                        _cell(AppStrings.total, headerStyle),
                        _cell('${totals.totalPieces}', headerStyle),
                        _cell('${totals.collectedPieces}', headerStyle),
                        _cell('${totals.remainingPieces}', headerStyle),
                        _cell(
                          totals.totalSquareFeet.toStringAsFixed(2),
                          headerStyle,
                        ),
                        _cell(
                          totals.collectedSquareFeet.toStringAsFixed(2),
                          headerStyle,
                        ),
                        _cell(
                          totals.remainingSquareFeet.toStringAsFixed(2),
                          headerStyle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _tappableCell(String size, String text, TextStyle? style) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() {
          _selectedSize = _selectedSize == size ? null : size;
        });
      },
      child: _cell(
        text,
        style?.copyWith(
          fontWeight: _selectedSize == size
              ? FontWeight.w800
              : style.fontWeight,
        ),
      ),
    );
  }

  static Widget _cell(String text, TextStyle? style) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Text(text, textAlign: TextAlign.center, style: style),
    );
  }

  static CustomerJobWorkSizeRow _sum(List<CustomerJobWorkSizeRow> rows) {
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
