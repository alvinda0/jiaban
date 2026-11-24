import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../bloc/promotion/promotion_bloc.dart';
import '../../bloc/promotion/promotion_event.dart';
import '../../bloc/promotion/promotion_state.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/tabbed_create_promotion_dialog.dart';

class PromotionPage extends StatefulWidget {
  const PromotionPage({super.key});

  @override
  State<PromotionPage> createState() => _PromotionPageState();
}

class _PromotionPageState extends State<PromotionPage> {
  final TextEditingController _searchController = TextEditingController();
  
  int _currentPage = 1;
  int _limit = 10;
  String? _selectedStatus;
  String? _searchQuery;

  @override
  void initState() {
    super.initState();
    _loadPromotions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadPromotions() {
    context.read<PromotionBloc>().add(LoadPromotions(
      page: _currentPage,
      limit: _limit,
      search: _searchQuery,
      status: _selectedStatus,
    ));
  }

  void _applyFilters() {
    setState(() {
      _currentPage = 1;
      _searchQuery = _searchController.text.isEmpty ? null : _searchController.text;
    });
    _loadPromotions();
  }

  void _resetFilters() {
    setState(() {
      _currentPage = 1;
      _limit = 10;
      _searchController.clear();
      _searchQuery = null;
      _selectedStatus = null;
    });
    _loadPromotions();
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active': return Colors.green;
      case 'inactive': return Colors.grey;
      case 'expired': return Colors.red;
      default: return Colors.grey;
    }
  }

  String _formatDiscount(String type, double value) {
    if (type == 'percent') {
      return '${value.toStringAsFixed(0)}%';
    } else {
      return NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    final dateFormat = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Promo'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => TabbedCreatePromotionDialog(
                    onSubmit: (data) {
                      context.read<PromotionBloc>().add(CreatePromotion(data));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Promo berhasil ditambahkan')),
                      );
                    },
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Tambah Promo'),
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
                        flex: 2,
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Cari promo...',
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
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedStatus,
                          decoration: InputDecoration(
                            labelText: 'Status',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('Semua')),
                            DropdownMenuItem(value: 'active', child: Text('Active')),
                            DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                            DropdownMenuItem(value: 'expired', child: Text('Expired')),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedStatus = value);
                            _applyFilters();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _applyFilters,
                        icon: const Icon(Icons.filter_alt),
                        label: const Text('Filter'),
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
              child: BlocBuilder<PromotionBloc, PromotionState>(
                builder: (context, state) {
                  if (state is PromotionLoading) {
                    return const Center(child: CircularProgressIndicator());
                  } else if (state is PromotionLoaded) {
                    if (state.promotions.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.local_offer_outlined, size: 64, color: Colors.grey[400]),
                            const SizedBox(height: 16),
                            Text('Tidak ada promo', style: TextStyle(color: Colors.grey[600])),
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
                                          DataColumn(label: Text('Nama Promo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Kode Promo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Diskon', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Max Diskon', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Periode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Limit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                          DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                                        ],
                                      rows: state.promotions.map((promo) {
                                        return DataRow(
                                          cells: [
                                            DataCell(
                                              SizedBox(
                                                width: 150,
                                                child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      promo.name,
                                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    Text(
                                                      promo.description,
                                                      style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.blue[50],
                                                  borderRadius: BorderRadius.circular(4),
                                                  border: Border.all(color: Colors.blue[200]!),
                                                ),
                                                child: Text(
                                                  promo.promoCode,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.blue,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Text(
                                                _formatDiscount(promo.discountType, promo.discountValue),
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                              ),
                                            ),
                                            DataCell(
                                              Text(
                                                currencyFormat.format(promo.maxDiscount),
                                                style: const TextStyle(fontSize: 12),
                                              ),
                                            ),
                                            DataCell(
                                              Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    dateFormat.format(promo.startDate),
                                                    style: const TextStyle(fontSize: 11),
                                                  ),
                                                  Text(
                                                    'sd ${dateFormat.format(promo.endDate)}',
                                                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            DataCell(
                                              Text(
                                                '${promo.usageLimit}x',
                                                style: const TextStyle(fontSize: 12),
                                              ),
                                            ),
                                            DataCell(
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: _getStatusColor(promo.status).withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  promo.status.toUpperCase(),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: _getStatusColor(promo.status),
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              IconButton(
                                                onPressed: () {
                                                  showDialog(
                                                    context: context,
                                                    builder: (dialogContext) => AlertDialog(
                                                      title: const Text('Hapus Promo'),
                                                      content: Text('Apakah Anda yakin ingin menghapus promo "${promo.name}"?'),
                                                      actions: [
                                                        TextButton(
                                                          onPressed: () => Navigator.of(dialogContext).pop(),
                                                          child: const Text('Batal'),
                                                        ),
                                                        ElevatedButton(
                                                          onPressed: () {
                                                            context.read<PromotionBloc>().add(DeletePromotion(promo.id));
                                                            Navigator.of(dialogContext).pop();
                                                            ScaffoldMessenger.of(context).showSnackBar(
                                                              const SnackBar(content: Text('Promo berhasil dihapus')),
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
                                          _loadPromotions();
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Text('Total: ${state.metadata.total} promo', style: const TextStyle(fontWeight: FontWeight.w500)),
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
                                            _loadPromotions();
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
                                            _loadPromotions();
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
                  } else if (state is PromotionError) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 64, color: Colors.red),
                          const SizedBox(height: 16),
                          Text(state.message),
                          const SizedBox(height: 16),
                          ElevatedButton(onPressed: _loadPromotions, child: const Text('Retry')),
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
