import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/category_repository.dart';
import '../../../data/models/product/product_response.dart';
import '../../../data/models/category/category_model.dart';
import '../../../core/network/dio_client.dart';
import '../../widgets/app_drawer.dart';

class StockProductPage extends StatefulWidget {
  const StockProductPage({super.key});

  @override
  State<StockProductPage> createState() => _StockProductPageState();
}

class _StockProductPageState extends State<StockProductPage> {
  late ProductRepository _productRepository;
  late CategoryRepository _categoryRepository;
  List<Product> _products = [];
  Map<String, CategoryModel> _categoriesMap = {};
  bool _isLoading = true;
  String? _errorMessage;
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _productRepository = ProductRepository(DioClient());
    _categoryRepository = CategoryRepository(DioClient());
    _loadData();
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    if (_hasLoadedOnce && !forceRefresh) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final productsResponse = await _productRepository.getProducts();
      final categoriesResponse = await _categoryRepository.getCategories();

      // Create categories map for quick lookup
      final categoriesMap = <String, CategoryModel>{};
      for (var category in categoriesResponse.data) {
        categoriesMap[category.id] = category;
      }

      setState(() {
        _products = productsResponse.data;
        _categoriesMap = categoriesMap;
        _isLoading = false;
        _hasLoadedOnce = true;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatCurrency(num amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  String _getCategoryName(String categoryId) {
    return _categoriesMap[categoryId]?.name ?? '-';
  }

  Future<void> _showEditStockDialog(Product product) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final qtyController = TextEditingController(text: '0');
        final minStockController = TextEditingController(
          text: product.minStock?.toInt().toString() ?? '0',
        );
        final currentStock = product.stockQty?.toInt() ?? 0;
        bool isAddMode = true; // Track if we're in add or reduce mode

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
                    'Kategori: ${_getCategoryName(product.categoryId)}',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 24),
                  // Current stock display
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
                  const SizedBox(height: 20),
                  SwitchListTile(
                    title: const Text('Track Stock'),
                    subtitle: const Text(
                      'Track stock selalu aktif untuk stok produk',
                    ),
                    value: true,
                    onChanged: null, // Disabled - tidak bisa diubah
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 16),
                  // Tab untuk Tambah/Kurang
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
                  // Input quantity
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
                      setDialogState(() {}); // Rebuild to show preview
                    },
                  ),
                  const SizedBox(height: 16),
                  // Preview of new stock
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
                  const SizedBox(height: 16),
                  TextField(
                    controller: minStockController,
                    decoration: const InputDecoration(
                      labelText: 'Minimum Stock',
                      border: OutlineInputBorder(),
                      helperText: 'Stok minimum untuk peringatan',
                    ),
                    keyboardType: TextInputType.number,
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
                onPressed: () async {
                  try {
                    final qtyInput = int.tryParse(qtyController.text) ?? 0;
                    final delta = isAddMode ? qtyInput : -qtyInput;
                    final newQty = currentStock + delta;
                    final minStock = int.tryParse(minStockController.text) ?? 0;

                    // Validate new stock is not negative
                    if (newQty < 0) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('⚠️ Stok tidak bisa negatif'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                      }
                      return;
                    }

                    debugPrint(
                      '📊 [STOCK UPDATE] Product: ${product.name}, Current: $currentStock, Mode: ${isAddMode ? 'ADD' : 'REDUCE'}, Input: $qtyInput, Delta: $delta, New: $newQty',
                    );

                    // Prepare update data
                    final updateData = {
                      'name': product.name,
                      'description': product.description ?? '',
                      'price': product.price,
                      'is_available': product.isAvailable,
                    };

                    // Only update stock if product already has stock tracking enabled
                    // and has existing stock_qty (not null)
                    if (product.trackStock && product.stockQty != null) {
                      updateData['track_stock'] = true;
                      updateData['stock_qty'] = newQty;
                      updateData['min_stock'] = minStock;
                    } else {
                      // If product doesn't track stock yet, show warning
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Produk ini belum mengaktifkan track stock. Silakan edit dari halaman Produk.',
                            ),
                            backgroundColor: Colors.orange,
                          ),
                        );
                      }
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop(false);
                      }
                      return;
                    }

                    // Update product
                    await _productRepository.updateProduct(
                      product.id,
                      updateData,
                      null, // no image
                    );
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  } catch (e) {
                    // Even if there's an error, try to refresh data
                    // because the update might have succeeded
                    _loadData(forceRefresh: true);

                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop(false);
                    }

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Update mungkin berhasil, silakan cek data. Error: $e',
                          ),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        );
      },
    );

    if (result == true && mounted) {
      _loadData(forceRefresh: true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Stok produk berhasil diupdate')),
      );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stok Produk')),
      drawer: const AppDrawer(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(_errorMessage!),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _loadData(forceRefresh: true),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _products.isEmpty
          ? Center(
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
            )
          : Container(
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
                      0: FlexColumnWidth(3), // Produk
                      1: FlexColumnWidth(2), // Kategori
                      2: FlexColumnWidth(1.5), // Harga
                      3: FlexColumnWidth(1.5), // HPP
                      4: FlexColumnWidth(1), // Quantity
                      5: FlexColumnWidth(1), // Min Stock
                      6: FlexColumnWidth(1.5), // Track Stock
                      7: FlexColumnWidth(1.5), // Status
                      8: FlexColumnWidth(1), // Action
                    },
                    border: TableBorder(
                      horizontalInside: BorderSide(
                        color: Colors.grey[200]!,
                        width: 1,
                      ),
                    ),
                    children: [
                      // Header Row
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
                      // Data Rows
                      ..._products.map((product) {
                        return TableRow(
                          children: [
                            // Product Name & Description
                            _buildDataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                  if (product.description?.isNotEmpty ?? false)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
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
                            // Category
                            _buildDataCell(
                              Text(
                                _getCategoryName(product.categoryId),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            // Price
                            _buildDataCell(
                              Text(
                                _formatCurrency(product.price),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            // Cost Price (HPP)
                            _buildDataCell(
                              Text(
                                product.costPrice != null
                                    ? _formatCurrency(product.costPrice!)
                                    : '-',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[700],
                                ),
                              ),
                            ),
                            // Quantity
                            _buildDataCell(
                              Center(
                                child: Text(
                                  product.stockQty?.toInt().toString() ?? '0',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            // Min Stock
                            _buildDataCell(
                              Center(
                                child: Text(
                                  product.minStock?.toInt().toString() ?? '0',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ),
                            ),
                            // Track Stock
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
                                    borderRadius: BorderRadius.circular(12),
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
                            // Status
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
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    product.isAvailable ? 'TERSEDIA' : 'HABIS',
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
                            // Action
                            _buildDataCell(
                              Center(
                                child: IconButton(
                                  icon: const Icon(Icons.edit, size: 20),
                                  color: Colors.blue,
                                  onPressed: () =>
                                      _showEditStockDialog(product),
                                  tooltip: 'Edit Track Stock',
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
