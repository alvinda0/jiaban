import 'package:flutter/material.dart';

class OrderFilters extends StatelessWidget {
  final TextEditingController searchController;
  final VoidCallback onApplyFilters;
  final VoidCallback onShowFilterDialog;
  final VoidCallback onResetFilters;
  final VoidCallback onRefresh;
  final VoidCallback onShowDailyReport;
  final VoidCallback onShowSalesReport;
  final bool hasActiveFilters;
  final bool isMergeMode;
  final Set<String> selectedOrderIds;
  final VoidCallback? onMergePayment;

  const OrderFilters({
    super.key,
    required this.searchController,
    required this.onApplyFilters,
    required this.onShowFilterDialog,
    required this.onResetFilters,
    required this.onRefresh,
    required this.onShowDailyReport,
    required this.onShowSalesReport,
    required this.hasActiveFilters,
    required this.isMergeMode,
    required this.selectedOrderIds,
    this.onMergePayment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.grey[100],
      child: Column(
        children: [
          // Main Control Row
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari customer...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onSubmitted: (_) => onApplyFilters(),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: onShowFilterDialog,
                icon: Icon(
                  hasActiveFilters ? Icons.filter_alt : Icons.filter_alt_outlined,
                  size: 18,
                ),
                label: Text(
                  hasActiveFilters ? 'Filter Aktif' : 'Filter',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: hasActiveFilters ? Colors.orange[600] : Colors.blue[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: onResetFilters,
                icon: const Icon(Icons.clear_all, size: 18),
                label: const Text('Reset', style: TextStyle(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh', style: TextStyle(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: onShowDailyReport,
                icon: const Icon(Icons.assessment, size: 18),
                label: const Text('Report', style: TextStyle(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: onShowSalesReport,
                icon: const Icon(Icons.inventory, size: 18),
                label: const Text('Sales', style: TextStyle(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Merge Mode Actions
          if (isMergeMode && selectedOrderIds.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton.icon(
                onPressed: onMergePayment,
                icon: const Icon(Icons.payment, size: 18),
                label: Text(
                  'Bayar ${selectedOrderIds.length} Order',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
