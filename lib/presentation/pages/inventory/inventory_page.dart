import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../bloc/inventory/inventory_bloc.dart';
import '../../bloc/inventory/inventory_event.dart';
import '../../bloc/inventory/inventory_state.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/create_inventory_dialog.dart';
import '../../widgets/update_inventory_dialog.dart';

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  final TextEditingController _searchController = TextEditingController();
  
  int _currentPage = 1;
  int _limit = 10;
  String? _searchQuery;

  @override
  void initState() {
    super.initState();
    _loadInventories();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadInventories() {
    context.read<InventoryBloc>().add(LoadInventories(
      page: _currentPage,
      limit: _limit,
      search: _searchQuery,
      sort: 'quantity_asc',
    ));
  }

  void _applyFilters() {
    setState(() {
      _currentPage = 1;
      _searchQuery = _searchController.text.isEmpty ? null : _searchController.text;
    });
    _loadInventories();
  }

  void _resetFilters() {
    setState(() {
      _currentPage = 1;
      _limit = 10;
      _searchController.clear();
      _searchQuery = null;
    });
    _loadInventories();
  }

  Color _getStockStatusColor(num quantity, num minimumStock) {
    if (quantity == 0) return Colors.red;
    if (quantity <= minimumStock) return Colors.orange;
    return Colors.green;
  }

  String _getStockStatusText(num quantity, num minimumStock) {
    if (quantity == 0) return 'Habis';
    if (quantity <= minimumStock) return 'Stok Rendah';
    return 'Tersedia';
  }

  Color _getPaymentStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PAID': return Colors.green;
      case 'UNPAID': return Colors.red;
      case 'PENDING': return Colors.orange;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bahan'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => CreateInventoryDialog(
                    onSubmit: (data) {
                      context.read<InventoryBloc>().add(CreateInventory(data));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Bahan berhasil ditambahkan')),
                      );
                    },
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Tambah Bahan'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: SafeArea(
        child: Column(
          children: [
            // Filter Section
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.grey[100],
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Cari bahan...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onSubmitted: (_) => _applyFilters(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _applyFilters,
                        icon: const Icon(Icons.search),
                        label: const Text('Cari'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _resetFilters,
                        icon: const Icon(Icons.clear),
                        label: const Text('Reset'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Table Section
            Expanded(
              child: BlocBuilder<InventoryBloc, InventoryState>(
                builder: (context, state) {
                  if (state is InventoryLoading) {
                    return const Center(child: CircularProgressIndicator());
                  } else if (state is InventoryLoaded) {
                    if (state.inventories.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey[400]),
                            const SizedBox(height: 16),
                            Text('Tidak ada bahan', style: TextStyle(color: Colors.grey[600])),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        Expanded(
                          child: Padding(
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
                                        columns: const [
                                          DataColumn(label: Text('Nama Bahan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('SKU', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Stok', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Harga/Unit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Vendor', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Status Bayar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Status Stok', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                        ],
                                      rows: state.inventories.map((item) {
                                        return DataRow(
                                          cells: [
                                            DataCell(
                                              SizedBox(
                                                width: 150,
                                                child: Text(
                                                  item.name,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.grey[100],
                                                  borderRadius: BorderRadius.circular(4),
                                                  border: Border.all(color: Colors.grey[300]!),
                                                ),
                                                child: Text(
                                                  item.sku,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontFamily: 'monospace',
                                                  ),
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${item.quantity} ${item.unit}',
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                                  ),
                                                  Text(
                                                    'Min: ${item.minimumStock} ${item.unit}',
                                                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            DataCell(
                                              Text(
                                                '${currencyFormat.format(item.price)}/${item.unit}',
                                                style: const TextStyle(fontSize: 12),
                                              ),
                                            ),
                                            DataCell(
                                              SizedBox(
                                                width: 120,
                                                child: Text(
                                                  item.vendorName,
                                                  style: const TextStyle(fontSize: 12),
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: _getPaymentStatusColor(item.vendorPaymentStatus).withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  item.vendorPaymentStatus,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: _getPaymentStatusColor(item.vendorPaymentStatus),
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: _getStockStatusColor(item.quantity, item.minimumStock).withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  _getStockStatusText(item.quantity, item.minimumStock),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: _getStockStatusColor(item.quantity, item.minimumStock),
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                    onPressed: () {
                                                      showDialog(
                                                        context: context,
                                                        builder: (dialogContext) => UpdateInventoryDialog(
                                                          inventory: item,
                                                          onSubmit: (name, quantity, unit, minimumStock) {
                                                            context.read<InventoryBloc>().add(
                                                              UpdateInventory(
                                                                id: item.id,
                                                                name: name,
                                                                quantity: quantity,
                                                                unit: unit,
                                                                minimumStock: minimumStock,
                                                              ),
                                                            );
                                                            ScaffoldMessenger.of(context).showSnackBar(
                                                              const SnackBar(content: Text('Bahan berhasil diupdate')),
                                                            );
                                                          },
                                                        ),
                                                      );
                                                    },
                                                    icon: const Icon(Icons.edit, size: 18),
                                                    tooltip: 'Edit',
                                                    style: IconButton.styleFrom(
                                                      backgroundColor: Colors.blue[50],
                                                      foregroundColor: Colors.blue,
                                                      padding: const EdgeInsets.all(8),
                                                      minimumSize: Size.zero,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  IconButton(
                                                    onPressed: () {
                                                      showDialog(
                                                        context: context,
                                                        builder: (dialogContext) => AlertDialog(
                                                          title: const Text('Hapus Bahan'),
                                                          content: Text('Apakah Anda yakin ingin menghapus bahan "${item.name}"?'),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () => Navigator.of(dialogContext).pop(),
                                                              child: const Text('Batal'),
                                                            ),
                                                            ElevatedButton(
                                                              onPressed: () {
                                                                context.read<InventoryBloc>().add(DeleteInventory(item.id));
                                                                Navigator.of(dialogContext).pop();
                                                                ScaffoldMessenger.of(context).showSnackBar(
                                                                  const SnackBar(content: Text('Bahan berhasil dihapus')),
                                                                );
                                                              },
                                                              style: ElevatedButton.styleFrom(
                                                                backgroundColor: Colors.red,
                                                                foregroundColor: Colors.white,
                                                              ),
                                                              child: const Text('Hapus'),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    },
                                                    icon: const Icon(Icons.delete, size: 18),
                                                    tooltip: 'Hapus',
                                                    style: IconButton.styleFrom(
                                                      backgroundColor: Colors.red[50],
                                                      foregroundColor: Colors.red,
                                                      padding: const EdgeInsets.all(8),
                                                      minimumSize: Size.zero,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        );
                                        }).toList(),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        // Pagination Section
                        Padding(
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
                                      value: _limit,
                                      underline: const SizedBox(),
                                      items: const [
                                        DropdownMenuItem(value: 10, child: Text('10')),
                                        DropdownMenuItem(value: 20, child: Text('20')),
                                        DropdownMenuItem(value: 50, child: Text('50')),
                                        DropdownMenuItem(value: 100, child: Text('100')),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) {
                                          setState(() {
                                            _limit = value;
                                            _currentPage = 1;
                                          });
                                          _loadInventories();
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Text('Total: ${state.metadata.total} bahan', style: const TextStyle(fontWeight: FontWeight.w500)),
                                ],
                              ),
                              // Page navigation
                              Row(
                                children: [
                                  Text('Halaman $_currentPage dari ${state.metadata.totalPages}', style: const TextStyle(fontWeight: FontWeight.w500)),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_left),
                                    onPressed: _currentPage > 1
                                        ? () {
                                            setState(() => _currentPage--);
                                            _loadInventories();
                                          }
                                        : null,
                                    style: IconButton.styleFrom(
                                      backgroundColor: _currentPage > 1 ? Colors.blue[50] : Colors.grey[200],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_right),
                                    onPressed: _currentPage < state.metadata.totalPages
                                        ? () {
                                            setState(() => _currentPage++);
                                            _loadInventories();
                                          }
                                        : null,
                                    style: IconButton.styleFrom(
                                      backgroundColor: _currentPage < state.metadata.totalPages ? Colors.blue[50] : Colors.grey[200],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          ),
                        ),
                      ],
                    );
                  } else if (state is InventoryError) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 64, color: Colors.red),
                          const SizedBox(height: 16),
                          Text(state.message),
                          const SizedBox(height: 16),
                          ElevatedButton(onPressed: _loadInventories, child: const Text('Retry')),
                        ],
                      ),
                    );
                  }
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
