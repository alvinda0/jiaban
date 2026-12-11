import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'dart:async';

import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/category_repository.dart';
import '../../../data/models/product/product_response.dart';
import '../../widgets/app_drawer.dart';
import '../../bloc/stock_product/stock_product_bloc.dart';
import '../../bloc/stock_product/stock_product_event.dart';
import '../../bloc/stock_product/stock_product_state.dart';

class StockProductPage extends StatelessWidget {
  const StockProductPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          StockProductBloc(context.read<ProductRepository>())
            ..add(LoadStockProducts(limit: 10)),
      child: _StockProductPageContent(),
    );
  }
}

class _StockProductPageContent extends StatefulWidget {
  _StockProductPageContent();

  @override
  State<_StockProductPageContent> createState() =>
      _StockProductPageContentState();
}

class _StockProductPageContentState extends State<_StockProductPageContent> {
  int _itemsPerPage = 10;
  static const List<int> limitOptions = [10, 25, 50, 100, 200, 500];

  String? _selectedCategoryId;
  List<dynamic> _categories = [];
  bool _categoriesLoading = false;

  int _currentPage = 1; // Track current page

  late final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _categoriesLoading = true;
    });
    try {
      final categoryRepo = context.read<CategoryRepository>();
      final response = await categoryRepo.getCategories();
      setState(() {
        _categories = response.data;
        _categoriesLoading = false;
      });
      debugPrint('📁 Categories loaded: ${_categories.length} categories');
    } catch (e) {
      debugPrint('❌ Error loading categories: $e');
      setState(() {
        _categoriesLoading = false;
      });
    }
  }

  late final _searchDebounce = _SearchDebounce(
    onSearch: (searchQuery) {
      debugPrint(
        '🔍 Debounce triggered - search: "$searchQuery", limit: $_itemsPerPage',
      );
      if (mounted) {
        setState(() {
          _currentPage = 1; // Reset to first page on search
        });
        context.read<StockProductBloc>().add(
          LoadStockProducts(
            page: 1,
            limit: _itemsPerPage,
            search: searchQuery.isEmpty ? null : searchQuery,
            categoryId: _selectedCategoryId,
          ),
        );
      }
    },
  );

  @override
  void dispose() {
    _searchDebounce.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _reload({int page = 1}) {
    if (!mounted) return;
    setState(() {
      _currentPage = page;
    });
    context.read<StockProductBloc>().add(
      LoadStockProducts(
        page: page,
        limit: _itemsPerPage,
        search: _searchController.text.isEmpty ? null : _searchController.text,
        categoryId: _selectedCategoryId,
      ),
    );
  }

  String _formatCurrency(num amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  String _getCategoryName(Product product) {
    // Use categoryName from product response instead of separate API call
    return product.categoryName.isNotEmpty ? product.categoryName : '-';
  }

  Future<void> _showEditStockDialog(
    BuildContext context,
    Product product,
  ) async {
    final bloc = context.read<StockProductBloc>(); // ← ambil di sini

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final qtyController = TextEditingController(text: '');
        final currentStock = product.stockQty.toInt();
        bool isAddMode = true;

        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Edit Stok Produk'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kategori: ${_getCategoryName(product)}',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Stok Saat Ini:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '$currentStock',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                isAddMode = true;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: isAddMode
                                    ? Colors.green[100]
                                    : Colors.transparent,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(8),
                                  bottomLeft: Radius.circular(8),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Tambah (+)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isAddMode
                                        ? Colors.green[700]
                                        : Colors.grey[600],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 48,
                          color: Colors.grey[300],
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                isAddMode = false;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: !isAddMode
                                    ? Colors.red[100]
                                    : Colors.transparent,
                                borderRadius: const BorderRadius.only(
                                  topRight: Radius.circular(8),
                                  bottomRight: Radius.circular(8),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Kurang (-)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: !isAddMode
                                        ? Colors.red[700]
                                        : Colors.grey[600],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: qtyController,
                    decoration: InputDecoration(
                      labelText: 'Jumlah',
                      border: const OutlineInputBorder(),
                      helperText: isAddMode
                          ? 'Input berapa banyak yang ditambah\nContoh: input 5 → stok jadi ${currentStock + 5}'
                          : 'Input berapa banyak yang dikurangi\nContoh: input 5 → stok jadi ${currentStock - 5}',
                      helperMaxLines: 2,
                      prefixIcon: Icon(isAddMode ? Icons.add : Icons.remove),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      setDialogState(() {});
                    },
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Stok Baru:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '${_calculateNewStock(currentStock, qtyController.text, isAddMode)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  final qtyInput = int.tryParse(qtyController.text) ?? 0;
                  if (qtyInput <= 0) return;
                  final delta = isAddMode ? qtyInput : -qtyInput;

                  bloc.add(
                    // ← pakai bloc, bukan context.read
                    AdjustStockQuantityWithProduct(
                      id: product.id,
                      product: product,
                      delta: delta.toDouble(),
                      newMinStock: product.minStock.toDouble(),
                      notes:
                          '${isAddMode ? 'Penambahan' : 'Pengurangan'} stok: $qtyInput unit',
                    ),
                  );

                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        );
      },
    );

    if (result == true) {
      // Reload dengan halaman saat ini, bukan reset ke page 1
      if (mounted) {
        context.read<StockProductBloc>().add(
          LoadStockProducts(
            page: _currentPage, // Gunakan halaman saat ini
            limit: _itemsPerPage,
            search: _searchController.text.isEmpty
                ? null
                : _searchController.text,
            categoryId: _selectedCategoryId,
          ),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Stok produk berhasil diupdate')),
        );
      }
    }
  }

  int _calculateNewStock(int currentStock, String qtyText, bool isAddMode) {
    final qtyInput = int.tryParse(qtyText) ?? 0;
    return isAddMode ? currentStock + qtyInput : currentStock - qtyInput;
  }

  Widget _buildHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
      ),
    );
  }

  Widget _buildDataCell(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: child,
    );
  }

  Widget _buildSkeletonLoader() {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SingleChildScrollView(
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(3),
              1: FlexColumnWidth(2),
              2: FlexColumnWidth(1.5),
              3: FlexColumnWidth(1.5),
              4: FlexColumnWidth(1),
              5: FlexColumnWidth(1),
              6: FlexColumnWidth(1.5),
              7: FlexColumnWidth(1.5),
              8: FlexColumnWidth(1),
            },
            border: TableBorder(
              horizontalInside: BorderSide(color: Colors.grey[200]!, width: 1),
            ),
            children: [
              TableRow(
                decoration: BoxDecoration(color: Colors.grey[200]),
                children: [
                  _buildHeaderCell('Produk'),
                  _buildHeaderCell('Kategori'),
                  _buildHeaderCell('Harga'),
                  _buildHeaderCell('HPP'),
                  _buildHeaderCell('Qty'),
                  _buildHeaderCell('Min Stock'),
                  _buildHeaderCell('Track Stock'),
                  _buildHeaderCell('Status'),
                  _buildHeaderCell('Action'),
                ],
              ),
              ...List.generate(
                5,
                (index) => TableRow(
                  children: List.generate(
                    9,
                    (cellIndex) => _buildDataCell(
                      Container(
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stok Produk'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white30),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: DropdownButton<int>(
                  value: _itemsPerPage,
                  underline: const SizedBox(),
                  isDense: true,
                  dropdownColor: Colors.grey[800],
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  items: limitOptions
                      .map(
                        (limit) => DropdownMenuItem(
                          value: limit,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4.0,
                            ),
                            child: Text('$limit'),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (newLimit) {
                    if (newLimit != null) {
                      setState(() {
                        _itemsPerPage = newLimit;
                        _currentPage = 1; // Reset to page 1
                      });
                      context.read<StockProductBloc>().add(
                        LoadStockProducts(
                          page: 1,
                          limit: newLimit,
                          search: _searchController.text.isEmpty
                              ? null
                              : _searchController.text,
                          categoryId: _selectedCategoryId,
                        ),
                      );
                    }
                  },
                ),
              ),
            ),
          ),
          BlocBuilder<StockProductBloc, StockProductState>(
            builder: (context, state) {
              return state is StockProductLoading
                  ? const SizedBox.shrink()
                  : IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: () {
                        context.read<StockProductBloc>().add(
                          LoadStockProducts(
                            page: _currentPage, // Gunakan halaman saat ini
                            limit: _itemsPerPage,
                            search: _searchController.text.isEmpty
                                ? null
                                : _searchController.text,
                            categoryId: _selectedCategoryId,
                          ),
                        );
                      },
                    );
            },
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: BlocListener<StockProductBloc, StockProductState>(
        listener: (context, state) {
          debugPrint('🔔 BlocListener triggered - State: ${state.runtimeType}');
        },
        child: BlocBuilder<StockProductBloc, StockProductState>(
          builder: (context, state) {
            if (state is StockProductLoading) {
              return _buildSkeletonLoader();
            }

            if (state is StockProductError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        state.message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        context.read<StockProductBloc>().add(
                          LoadStockProducts(limit: _itemsPerPage),
                        );
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            if (state is StockProductLoaded) {
              final products = state.products;
              final pagination = state.pagination;

              // Use server-side pagination from API
              final currentPage = pagination?.page ?? 1;

              // Update local state dengan halaman dari server
              if (_currentPage != currentPage) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    setState(() {
                      _currentPage = currentPage;
                    });
                  }
                });
              }

              final totalItems = pagination?.total ?? 0;
              final totalPages = pagination?.totalPages ?? 1;
              final startIndex = ((currentPage - 1) * _itemsPerPage) + 1;
              final endIndex = (startIndex + products.length - 1).clamp(
                0,
                totalItems,
              );

              if (products.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.inventory_outlined,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Belum ada produk',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children: [
                  // Filter Bar - 1 baris dengan search, category, limit
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        // Search Field
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _searchController,
                            onChanged: (value) {
                              debugPrint('⌨️ Search input changed: "$value"');
                              _searchDebounce.call(value);
                              setState(() {});
                            },
                            decoration: InputDecoration(
                              hintText: 'Cari produk...',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        _searchController.clear();
                                        _searchDebounce.call('');
                                      },
                                    )
                                  : null,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Category Filter
                        Expanded(
                          flex: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey[300]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                              ),
                              child: _categoriesLoading
                                  ? const SizedBox(
                                      height: 48,
                                      child: Center(
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      ),
                                    )
                                  : DropdownButton<String?>(
                                      value: _selectedCategoryId,
                                      isExpanded: true,
                                      underline: const SizedBox(),
                                      hint: const Text('Semua Kategori'),
                                      items: [
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Semua Kategori'),
                                        ),
                                        ..._categories
                                            .map<DropdownMenuItem<String?>>((
                                              category,
                                            ) {
                                              return DropdownMenuItem<String?>(
                                                value: category.id,
                                                child: Text(
                                                  category.name ?? 'Unknown',
                                                ),
                                              );
                                            }),
                                      ],
                                      onChanged: (value) {
                                        setState(() {
                                          _selectedCategoryId = value;
                                          _currentPage = 1; // Reset to page 1
                                        });
                                        context.read<StockProductBloc>().add(
                                          LoadStockProducts(
                                            page: 1,
                                            limit: _itemsPerPage,
                                            search:
                                                _searchController.text.isEmpty
                                                ? null
                                                : _searchController.text,
                                            categoryId: value,
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Limit Selector
                        Row(
                          children: [
                            Text(
                              'Limit:',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey[300]!),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: DropdownButton<int>(
                                value: _itemsPerPage,
                                underline: const SizedBox(),
                                isDense: true,
                                items: limitOptions
                                    .map(
                                      (limit) => DropdownMenuItem(
                                        value: limit,
                                        child: Text('$limit'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (newLimit) {
                                  if (newLimit != null) {
                                    setState(() {
                                      _itemsPerPage = newLimit;
                                      _currentPage = 1; // Reset to page 1
                                    });
                                    context.read<StockProductBloc>().add(
                                      LoadStockProducts(
                                        page: 1,
                                        limit: newLimit,
                                        search: _searchController.text.isEmpty
                                            ? null
                                            : _searchController.text,
                                        categoryId: _selectedCategoryId,
                                      ),
                                    );
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Table
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SingleChildScrollView(
                          child: Table(
                            columnWidths: const {
                              0: FlexColumnWidth(3),
                              1: FlexColumnWidth(2),
                              2: FlexColumnWidth(1.5),
                              3: FlexColumnWidth(1.5),
                              4: FlexColumnWidth(1),
                              5: FlexColumnWidth(1),
                              6: FlexColumnWidth(1.5),
                              7: FlexColumnWidth(1.5),
                              8: FlexColumnWidth(1),
                            },
                            border: TableBorder(
                              horizontalInside: BorderSide(
                                color: Colors.grey[200]!,
                                width: 1,
                              ),
                            ),
                            children: [
                              TableRow(
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                ),
                                children: [
                                  _buildHeaderCell('Produk'),
                                  _buildHeaderCell('Kategori'),
                                  _buildHeaderCell('Harga'),
                                  _buildHeaderCell('HPP'),
                                  _buildHeaderCell('Qty'),
                                  _buildHeaderCell('Min Stock'),
                                  _buildHeaderCell('Track Stock'),
                                  _buildHeaderCell('Status'),
                                  _buildHeaderCell('Action'),
                                ],
                              ),
                              ...products.map((product) {
                                return TableRow(
                                  children: [
                                    _buildDataCell(
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            product.name,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (product.description?.isNotEmpty ??
                                              false)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 4,
                                              ),
                                              child: Text(
                                                product.description ?? '',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[600],
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    _buildDataCell(
                                      Text(
                                        _getCategoryName(product),
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                    _buildDataCell(
                                      Text(
                                        _formatCurrency(product.price),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    _buildDataCell(
                                      Text(
                                        _formatCurrency(product.costPrice),
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ),
                                    _buildDataCell(
                                      Center(
                                        child: Text(
                                          product.stockQty.toInt().toString(),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    _buildDataCell(
                                      Center(
                                        child: Text(
                                          product.minStock.toInt().toString(),
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ),
                                    ),
                                    _buildDataCell(
                                      Center(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: product.trackStock
                                                ? Colors.blue[100]
                                                : Colors.grey[200],
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            product.trackStock ? 'YA' : 'TIDAK',
                                            style: TextStyle(
                                              color: product.trackStock
                                                  ? Colors.blue[700]
                                                  : Colors.grey[700],
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _buildDataCell(
                                      Center(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: product.isAvailable
                                                ? Colors.green[100]
                                                : Colors.red[100],
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            product.isAvailable
                                                ? 'TERSEDIA'
                                                : 'HABIS',
                                            style: TextStyle(
                                              color: product.isAvailable
                                                  ? Colors.green[700]
                                                  : Colors.red[700],
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _buildDataCell(
                                      Center(
                                        child: IconButton(
                                          icon: const Icon(
                                            Icons.edit,
                                            size: 20,
                                          ),
                                          color: Colors.blue,
                                          onPressed: () => _showEditStockDialog(
                                            context,
                                            product,
                                          ),
                                          tooltip: 'Edit Stok',
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Pagination Footer
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: Colors.grey[200]!)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Menampilkan $startIndex-$endIndex dari $totalItems',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chevron_left),
                              onPressed: currentPage > 1
                                  ? () {
                                      setState(() {
                                        _currentPage = currentPage - 1;
                                      });
                                      context.read<StockProductBloc>().add(
                                        LoadStockProducts(
                                          page: currentPage - 1,
                                          limit: _itemsPerPage,
                                          search: _searchController.text.isEmpty
                                              ? null
                                              : _searchController.text,
                                          categoryId: _selectedCategoryId,
                                        ),
                                      );
                                    }
                                  : null,
                            ),
                            Text(
                              'Halaman $currentPage dari $totalPages',
                              style: const TextStyle(fontSize: 12),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              onPressed: currentPage < totalPages
                                  ? () {
                                      setState(() {
                                        _currentPage = currentPage + 1;
                                      });
                                      context.read<StockProductBloc>().add(
                                        LoadStockProducts(
                                          page: currentPage + 1,
                                          limit: _itemsPerPage,
                                          search: _searchController.text.isEmpty
                                              ? null
                                              : _searchController.text,
                                          categoryId: _selectedCategoryId,
                                        ),
                                      );
                                    }
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            return _buildSkeletonLoader();
          },
        ),
      ),
    );
  }
}

/// Helper class untuk debounce search input
class _SearchDebounce {
  final Function(String) onSearch;
  Timer? _debounceTimer;
  static const Duration _debounceDuration = Duration(milliseconds: 500);

  _SearchDebounce({required this.onSearch});

  void call(String searchQuery) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      onSearch(searchQuery);
    });
  }

  void dispose() {
    _debounceTimer?.cancel();
  }
}
