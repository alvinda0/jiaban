import 'package:flutter/material.dart';

class DataTableWidget<T> extends StatelessWidget {
  final List<DataColumn> columns;
  final List<T> items;
  final List<DataCell> Function(T item) buildCells;
  final String emptyMessage;
  final IconData emptyIcon;

  const DataTableWidget({
    super.key,
    required this.columns,
    required this.items,
    required this.buildCells,
    this.emptyMessage = 'Tidak ada data',
    this.emptyIcon = Icons.inbox_outlined,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(emptyIcon, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(emptyMessage, style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DataTable(
                    headingRowHeight: 40,
                    dataRowMinHeight: 50,
                    dataRowMaxHeight: 50,
                    columnSpacing: 16,
                    headingRowColor: WidgetStateProperty.all(Colors.grey[200]),
                    border: TableBorder(
                      horizontalInside: BorderSide(color: Colors.grey[300]!, width: 1),
                      verticalInside: BorderSide(color: Colors.grey[300]!, width: 1),
                    ),
                    columns: columns,
                    rows: items.map((item) {
                      return DataRow(cells: buildCells(item));
                    }).toList(),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
