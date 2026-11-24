import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/repositories/category_repository.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/models/category/category_model.dart';
import '../../../data/models/product/product_response.dart';
import '../../../core/network/dio_client.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/update_product_dialog.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  late CategoryRepository _categoryRepository;
  late ProductRepository _productRepository;
  List<CategoryModel> _categories = [];
  Map<String, int> _productCounts = {};
  Set<String> _expandedCategories = {}; // Track which categories are expanded
  bool _isLoading = true;
  String? _errorMessage;
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _categoryRepository = CategoryRepository(DioClient());
    _productRepository = ProductRepository(DioClient());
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
      final categoriesResponse = await _categoryRepository.getCategories();
      final productsResponse = await _productRepository.getProducts();

      // Count products per category
      final productCounts = <String, int>{};
      for (var product in productsResponse.data) {
        productCounts[product.categoryId] = (productCounts[product.categoryId] ?? 0) + 1;
      }

      setState(() {
        _categories = categoriesResponse.data;
        _productCounts = productCounts;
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

  Future<void> _showCreateDialog() async {
    final nameController = TextEditingController();
    final positionController = TextEditingController(text: '0');
    bool isActive = true;
    String? selectedParentId;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tambah Kategori'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Kategori',
                    border: OutlineInputBorder(),
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedParentId,
                  decoration: const InputDecoration(
                    labelText: 'Parent Kategori (Opsional)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('-- Tidak ada parent --'),
                    ),
                    ..._getParentCategories().map((category) {
                      return DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      );
                    }).toList(),
                  ],
                  onChanged: (value) {
                    setDialogState(() {
                      selectedParentId = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: positionController,
                  decoration: const InputDecoration(
                    labelText: 'Posisi',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('Status Aktif'),
                  value: isActive,
                  onChanged: (value) {
                    setDialogState(() {
                      isActive = value;
                    });
                  },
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
                if (nameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Nama kategori harus diisi')),
                  );
                  return;
                }

                try {
                  await _categoryRepository.createCategory(
                    name: nameController.text.trim(),
                    parentId: selectedParentId,
                    sortOrder: int.tryParse(positionController.text) ?? 0,
                    isActive: isActive,
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')),
                    );
                  }
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (result == true && mounted) {
      _loadData(forceRefresh: true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kategori berhasil ditambahkan')),
      );
    }
  }

  Future<void> _showEditDialog(CategoryModel category) async {
    final nameController = TextEditingController(text: category.name);
    final positionController = TextEditingController(text: category.sortOrder.toString());
    bool isActive = category.isActive;
    String? selectedParentId = category.parentId;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Kategori'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Kategori',
                    border: OutlineInputBorder(),
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedParentId,
                  decoration: const InputDecoration(
                    labelText: 'Parent Kategori (Opsional)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('-- Tidak ada parent --'),
                    ),
                    ..._getParentCategories()
                        .where((cat) => cat.id != category.id) // Exclude self
                        .map((cat) {
                      return DropdownMenuItem(
                        value: cat.id,
                        child: Text(cat.name),
                      );
                    }).toList(),
                  ],
                  onChanged: (value) {
                    setDialogState(() {
                      selectedParentId = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: positionController,
                  decoration: const InputDecoration(
                    labelText: 'Posisi',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('Status Aktif'),
                  value: isActive,
                  onChanged: (value) {
                    setDialogState(() {
                      isActive = value;
                    });
                  },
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
                if (nameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Nama kategori harus diisi')),
                  );
                  return;
                }

                try {
                  await _categoryRepository.updateCategory(
                    id: category.id,
                    name: nameController.text.trim(),
                    parentId: selectedParentId,
                    sortOrder: int.tryParse(positionController.text) ?? 0,
                    isActive: isActive,
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')),
                    );
                  }
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (result == true && mounted) {
      _loadData(forceRefresh: true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kategori berhasil diupdate')),
      );
    }
  }

  Future<void> _deleteCategory(CategoryModel category) async {
    final productCount = _productCounts[category.id] ?? 0;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Kategori'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Apakah Anda yakin ingin menghapus kategori "${category.name}"?'),
            if (productCount > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  border: Border.all(color: Colors.orange[200]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: Colors.orange[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kategori ini memiliki $productCount produk',
                        style: TextStyle(color: Colors.orange[900]),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await _categoryRepository.deleteCategory(category.id);
        _loadData(forceRefresh: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kategori berhasil dihapus')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Exception: ', '')),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  // Get parent categories (categories without parent_id)
  List<CategoryModel> _getParentCategories() {
    return _categories.where((cat) => cat.parentId == null || cat.parentId!.isEmpty).toList();
  }

  // Get subcategories for a parent
  List<CategoryModel> _getSubcategories(String parentId) {
    return _categories.where((cat) => cat.parentId == parentId).toList();
  }

  // Build table rows with hierarchy
  List<TableRow> _buildTableRows() {
    final rows = <TableRow>[];
    
    for (var parent in _getParentCategories()) {
      final hasChildren = _getSubcategories(parent.id).isNotEmpty;
      final isExpanded = _expandedCategories.contains(parent.id);
      
      // Add parent row
      rows.add(_buildCategoryRow(parent, isParent: true, hasChildren: hasChildren, isExpanded: isExpanded));
      
      // Add children rows if expanded
      if (isExpanded && hasChildren) {
        for (var child in _getSubcategories(parent.id)) {
          rows.add(_buildCategoryRow(child, isParent: false));
        }
      }
    }
    
    return rows;
  }

  TableRow _buildCategoryRow(
    CategoryModel category, {
    required bool isParent,
    bool hasChildren = false,
    bool isExpanded = false,
  }) {
    final productCount = _productCounts[category.id] ?? 0;
    
    return TableRow(
      children: [
        // Category Name with expand/collapse
        _buildDataCell(
          Row(
            children: [
              if (isParent && hasChildren)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isExpanded) {
                        _expandedCategories.remove(category.id);
                      } else {
                        _expandedCategories.add(category.id);
                      }
                    });
                  },
                  child: Icon(
                    isExpanded ? Icons.expand_more : Icons.chevron_right,
                    size: 20,
                    color: Colors.grey[600],
                  ),
                )
              else if (!isParent)
                const SizedBox(width: 20),
              if (!isParent)
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 8),
                  child: Icon(
                    Icons.subdirectory_arrow_right,
                    size: 16,
                    color: Colors.grey[400],
                  ),
                ),
              Expanded(
                child: Text(
                  category.name,
                  style: TextStyle(
                    fontWeight: isParent ? FontWeight.w600 : FontWeight.w500,
                    color: isParent ? Colors.black87 : Colors.black54,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Position
        _buildDataCell(
          Text(
            category.sortOrder.toString(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isParent ? Colors.black87 : Colors.black54,
            ),
          ),
          centered: true,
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
                color: category.isActive
                    ? Colors.green[100]
                    : Colors.grey[300],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                category.isActive ? 'AKTIF' : 'NONAKTIF',
                style: TextStyle(
                  color: category.isActive
                      ? Colors.green[700]
                      : Colors.grey[700],
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          centered: true,
        ),
        // Product Count
        _buildDataCell(
          Center(
            child: GestureDetector(
              onTap: productCount > 0
                  ? () {
                      // Navigate to products page filtered by this category
                      final categoryProducts = _categories
                          .where((cat) => cat.id == category.id)
                          .toList();
                      
                      if (categoryProducts.isNotEmpty) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CategoryProductsDetailPage(
                              categoryId: category.id,
                              categoryName: category.name,
                            ),
                          ),
                        ).then((_) {
                          // Refresh after coming back
                          _loadData(forceRefresh: true);
                        });
                      }
                    }
                  : null,
              child: Text(
                '$productCount produk',
                style: TextStyle(
                  color: productCount > 0
                      ? Colors.blue[600]
                      : Colors.grey[600],
                  decoration: productCount > 0
                      ? TextDecoration.underline
                      : null,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          centered: true,
        ),
        // Actions
        _buildDataCell(
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                  onPressed: () => _showEditDialog(category),
                  tooltip: 'Edit',
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                  onPressed: () => _deleteCategory(category),
                  tooltip: 'Hapus',
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          centered: true,
        ),
      ],
    );
  }

  Widget _buildHeaderCell(String text, {bool centered = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
        textAlign: centered ? TextAlign.center : TextAlign.left,
      ),
    );
  }

  Widget _buildDataCell(Widget child, {bool centered = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kategori'),
      ),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateDialog,
        backgroundColor: Colors.red,
        child: const Icon(Icons.add, color: Colors.white),
      ),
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
              : _categories.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.category_outlined, size: 64, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'Belum ada kategori',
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
                              0: FlexColumnWidth(3), // Kategori
                              1: FlexColumnWidth(1.5), // Posisi
                              2: FlexColumnWidth(2), // Status
                              3: FlexColumnWidth(2.5), // Jumlah Produk
                              4: FlexColumnWidth(2), // Action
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
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                ),
                                children: [
                                  _buildHeaderCell('Kategori'),
                                  _buildHeaderCell('Posisi', centered: true),
                                  _buildHeaderCell('Status', centered: true),
                                  _buildHeaderCell('Jumlah Produk', centered: true),
                                  _buildHeaderCell('Action', centered: true),
                                ],
                              ),
                              // Data Rows with hierarchy
                              ..._buildTableRows(),
                            ],
                          ),
                        ),
                      ),
                    ),
    );
  }
}


// Category Products Detail Page
class CategoryProductsDetailPage extends StatefulWidget {
  final String categoryId;
  final String categoryName;

  const CategoryProductsDetailPage({
    super.key,
    required this.categoryId,
    required this.categoryName,
  });

  @override
  State<CategoryProductsDetailPage> createState() => _CategoryProductsDetailPageState();
}

class _CategoryProductsDetailPageState extends State<CategoryProductsDetailPage> {
  late ProductRepository _productRepository;
  List<Product> _products = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _productRepository = ProductRepository(DioClient());
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final productsResponse = await _productRepository.getProducts();
      final filteredProducts = productsResponse.data
          .where((p) => p.categoryId == widget.categoryId)
          .toList();

      setState(() {
        _products = filteredProducts;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteProduct(Product product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Produk'),
        content: Text('Apakah Anda yakin ingin menghapus "${product.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await _productRepository.deleteProduct(product.id);
        _loadProducts();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Produk berhasil dihapus')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Exception: ', '')),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    final screenWidth = MediaQuery.of(context).size.width;
    
    // Responsive grid
    int crossAxisCount;
    if (screenWidth > 1200) {
      crossAxisCount = 8;
    } else if (screenWidth > 900) {
      crossAxisCount = 6;
    } else if (screenWidth > 600) {
      crossAxisCount = 4;
    } else {
      crossAxisCount = 3;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.categoryName),
      ),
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
                        onPressed: _loadProducts,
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
                          Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'Tidak ada produk di kategori ini',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(8),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        childAspectRatio: 0.85,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: _products.length,
                      itemBuilder: (context, index) {
                        final product = _products[index];

                        return InkWell(
                          onTap: () async {
                            // Show edit dialog
                            final result = await showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder: (dialogContext) => UpdateProductDialog(product: product),
                            );

                            if (result == true && mounted) {
                              _loadProducts();
                            }
                          },
                          onLongPress: () async {
                            // Show delete confirmation on long press
                            _deleteProduct(product);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF5F5F5),
                              border: Border.all(
                                color: Colors.black,
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final cardHeight = constraints.maxHeight;
                                final imageHeight = cardHeight * 0.7;

                                return Column(
                                  children: [
                                    // Product Image
                                    if (product.imageUrl.isNotEmpty)
                                      ClipRRect(
                                        borderRadius: const BorderRadius.vertical(
                                          top: Radius.circular(10),
                                        ),
                                        child: Image.network(
                                          product.imageUrl,
                                          height: imageHeight,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return Container(
                                              height: imageHeight,
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                color: Colors.grey[300],
                                                borderRadius: const BorderRadius.vertical(
                                                  top: Radius.circular(10),
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.image,
                                                size: 40,
                                                color: Colors.grey,
                                              ),
                                            );
                                          },
                                        ),
                                      )
                                    else
                                      Container(
                                        height: imageHeight,
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          color: Colors.grey[300],
                                          borderRadius: const BorderRadius.vertical(
                                            top: Radius.circular(10),
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.restaurant_menu,
                                          size: 40,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    // Product Info
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4.0,
                                          vertical: 2.0,
                                        ),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              product.name,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1F1F1F),
                                                letterSpacing: -0.3,
                                              ),
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 1),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  currencyFormat.format(product.price),
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF0EA5E9),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 3,
                                                    vertical: 1,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: product.isAvailable
                                                        ? const Color(0xFF10B981).withOpacity(0.15)
                                                        : const Color(0xFFEF4444).withOpacity(0.12),
                                                    borderRadius: BorderRadius.circular(999),
                                                  ),
                                                  child: Text(
                                                    product.isAvailable ? 'Aktif' : 'Off',
                                                    style: TextStyle(
                                                      fontSize: 7,
                                                      fontWeight: FontWeight.w500,
                                                      color: product.isAvailable
                                                          ? const Color(0xFF34D399)
                                                          : const Color(0xFFF87171),
                                                    ),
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
                              },
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
