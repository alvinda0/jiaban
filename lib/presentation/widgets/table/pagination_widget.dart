import 'package:flutter/material.dart';

class PaginationWidget extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final int limit;
  final int totalItems;
  final String itemLabel;
  final Function(int) onPageChanged;
  final Function(int) onLimitChanged;
  final List<int> limitOptions;

  const PaginationWidget({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.limit,
    required this.totalItems,
    required this.itemLabel,
    required this.onPageChanged,
    required this.onLimitChanged,
    this.limitOptions = const [10, 20, 50, 100],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Limit selector
            Row(
              children: [
                const Text('Tampilkan: ', style: TextStyle(fontWeight: FontWeight.w500)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[400]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButton<int>(
                    value: limit,
                    underline: const SizedBox(),
                    items: limitOptions.map((value) {
                      return DropdownMenuItem(
                        value: value,
                        child: Text('$value'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        onLimitChanged(value);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Total: $totalItems $itemLabel',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            // Page navigation
            Row(
              children: [
                Text(
                  'Halaman $currentPage dari $totalPages',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: currentPage > 1 ? () => onPageChanged(currentPage - 1) : null,
                  style: IconButton.styleFrom(
                    backgroundColor: currentPage > 1 ? Colors.blue[50] : Colors.grey[200],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: currentPage < totalPages ? () => onPageChanged(currentPage + 1) : null,
                  style: IconButton.styleFrom(
                    backgroundColor: currentPage < totalPages ? Colors.blue[50] : Colors.grey[200],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
