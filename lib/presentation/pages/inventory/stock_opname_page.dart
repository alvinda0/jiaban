import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import '../../bloc/inventory/inventory_bloc.dart';
import '../../bloc/inventory/inventory_event.dart';
import '../../bloc/inventory/inventory_state.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/create_stock_opname_dialog.dart';
import '../../widgets/export_stock_opname_dialog.dart';
import '../../../data/models/inventory/inventory_model.dart';

class StockOpnamePage extends StatefulWidget {
  const StockOpnamePage({super.key});

  @override
  State<StockOpnamePage> createState() => _StockOpnamePageState();
}

class _StockOpnamePageState extends State<StockOpnamePage> {
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  
  DateTime? _startDate;
  DateTime? _endDate;
  List<InventoryModel>? _cachedInventories;
  InventoryState? _lastStockOpnameState;

  @override
  void initState() {
    super.initState();
    _loadStockOpname();
    _loadInventories();
  }

  void _loadInventories() {
    context.read<InventoryBloc>().add(LoadInventories(limit: 1000));
  }

  Future<void> _onRefresh() async {
    _loadStockOpname();
    _loadInventories();
    // Wait a bit for the data to load
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  void _loadStockOpname() {
    context.read<InventoryBloc>().add(LoadStockOpnameSummary(
      startDate: _startDate != null ? DateFormat('yyyy-MM-dd').format(_startDate!) : null,
      endDate: _endDate != null ? DateFormat('yyyy-MM-dd').format(_endDate!) : null,
    ));
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isStartDate ? (_startDate ?? DateTime.now()) : (_endDate ?? DateTime.now()),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
          _startDateController.text = DateFormat('yyyy-MM-dd').format(picked);
        } else {
          _endDate = picked;
          _endDateController.text = DateFormat('yyyy-MM-dd').format(picked);
        }
      });
    }
  }

  void _applyFilters() {
    _loadStockOpname();
  }

  void _resetFilters() {
    setState(() {
      _startDate = null;
      _endDate = null;
      _startDateController.clear();
      _endDateController.clear();
    });
    _loadStockOpname();
  }

  Color _getDeltaColor(num delta) {
    if (delta < 0) return Colors.red;
    if (delta > 0) return Colors.green;
    return Colors.grey;
  }

  IconData _getDeltaIcon(num delta) {
    if (delta < 0) return Icons.arrow_downward;
    if (delta > 0) return Icons.arrow_upward;
    return Icons.remove;
  }

  void _showCreateDialog() {
    if (_cachedInventories == null || _cachedInventories!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Memuat data bahan...')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => CreateStockOpnameDialog(
        inventories: _cachedInventories!,
        onSuccess: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Stock opname berhasil dicatat')),
          );
          _loadStockOpname();
        },
      ),
    );
  }

  void _showExportDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => ExportStockOpnameDialog(
        onExport: (startDate, endDate) {
          context.read<InventoryBloc>().add(ExportStockOpname(
            startDate: startDate,
            endDate: endDate,
          ));
        },
      ),
    );
  }

  Future<void> _handleExport(String data) async {
    try {
      // Get downloads directory
      final directory = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final filePath = '${directory.path}/stock_opname_$timestamp.csv';
      
      // Write file
      final file = File(filePath);
      await file.writeAsString(data);
      
      if (mounted) {
        Navigator.of(context).pop(); // Close export dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('File berhasil diunduh: $filePath'),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'OK',
              onPressed: () {},
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close export dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan file: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock Opname'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              onPressed: _showExportDialog,
              icon: const Icon(Icons.download),
              label: const Text('Export'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.green,
                side: const BorderSide(color: Colors.green),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: _showCreateDialog,
              icon: const Icon(Icons.add),
              label: const Text('Catat Stock Opname'),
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
                          controller: _startDateController,
                          decoration: InputDecoration(
                            labelText: 'Tanggal Mulai',
                            prefixIcon: const Icon(Icons.calendar_today),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          readOnly: true,
                          onTap: () => _selectDate(context, true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _endDateController,
                          decoration: InputDecoration(
                            labelText: 'Tanggal Akhir',
                            prefixIcon: const Icon(Icons.calendar_today),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          readOnly: true,
                          onTap: () => _selectDate(context, false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _applyFilters,
                        icon: const Icon(Icons.search),
                        label: const Text('Filter'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _resetFilters,
                        icon: const Icon(Icons.clear),
                        label: const Text('Reset'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Table Section
            Expanded(
              child: BlocListener<InventoryBloc, InventoryState>(
                listener: (context, state) {
                  if (state is StockOpnameExported) {
                    _handleExport(state.data);
                  } else if (state is StockOpnameExportError) {
                    Navigator.of(context).pop(); // Close export dialog
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Gagal export: ${state.message}'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  } else if (state is InventoryLoaded) {
                    // Cache inventories for dialog
                    setState(() {
                      _cachedInventories = state.inventories;
                    });
                  } else if (state is StockOpnameLoading || state is StockOpnameLoaded || state is StockOpnameError) {
                    // Save last stock opname state
                    setState(() {
                      _lastStockOpnameState = state;
                    });
                  }
                },
                child: BlocBuilder<InventoryBloc, InventoryState>(
                  builder: (context, state) {
                  // Use last stock opname state if current state is inventory loading
                  final displayState = (state is InventoryLoading || state is InventoryLoaded) && _lastStockOpnameState != null
                      ? _lastStockOpnameState!
                      : state;

                  if (displayState is StockOpnameLoading) {
                    return const Center(child: CircularProgressIndicator());
                  } else if (displayState is StockOpnameLoaded) {
                    if (displayState.summaries.isEmpty) {
                      return RefreshIndicator(
                        onRefresh: _onRefresh,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: SizedBox(
                            height: MediaQuery.of(context).size.height - 300,
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey[400]),
                                  const SizedBox(height: 16),
                                  Text('Tidak ada data stock opname', style: TextStyle(color: Colors.grey[600])),
                                  const SizedBox(height: 8),
                                  Text('Tarik ke bawah untuk refresh', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: _onRefresh,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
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
                                      DataColumn(label: Text('Stok Sebelumnya', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                      DataColumn(label: Text('Stok Dihitung', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                      DataColumn(label: Text('Selisih', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                      DataColumn(label: Text('Tanggal', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                    ],
                                    rows: displayState.summaries.map((item) {
                                      return DataRow(
                                        cells: [
                                          DataCell(
                                            SizedBox(
                                              width: 150,
                                              child: Text(
                                                item.inventoryName,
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
                                            Text(
                                              '${item.previousQuantity} ${item.unit}',
                                              style: const TextStyle(fontSize: 12),
                                            ),
                                          ),
                                          DataCell(
                                            Text(
                                              '${item.countedQuantity} ${item.unit}',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          DataCell(
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: _getDeltaColor(item.delta).withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    _getDeltaIcon(item.delta),
                                                    size: 14,
                                                    color: _getDeltaColor(item.delta),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '${item.delta} ${item.unit}',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: _getDeltaColor(item.delta),
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Text(
                                              DateFormat('dd MMM yyyy, HH:mm').format(item.date.toLocal()),
                                              style: const TextStyle(fontSize: 12),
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
                  );
                  } else if (displayState is StockOpnameError) {
                    return RefreshIndicator(
                      onRefresh: _onRefresh,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          height: MediaQuery.of(context).size.height - 300,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                                const SizedBox(height: 16),
                                Text(displayState.message),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: _loadStockOpname,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return const Center(child: CircularProgressIndicator());
                },
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
