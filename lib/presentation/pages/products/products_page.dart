import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/repositories/category_repository.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/models/category/category_model.dart';
import '../../../core/network/dio_client.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/create_product_dialog.dart';
import '../../widgets/update_product_dialog.dart';
import '../../../data/models/product/product_response.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  late CategoryRepository _categoryRepository;
  late ProductRepository _productRepository;
  List<CategoryModel> _categories = [];
  List<Product> _products = [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _hasLoadedOnce = false; // Flag to track if data has been loaded

  @override
  void initState() {
    super.initState();
    _categoryRepository = CategoryRepository(DioClient());
    _productRepository = ProductRepository(DioClient());
    _loadData();
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    // Skip loading if data already loaded and not forcing refresh
    if (_hasLoadedOnce && !forceRefresh) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Load categories and products separately
      final categoriesResponse = await _categoryRepository.getCategories();
      final productsResponse = await _productRepository.getProducts();
      
      setState(() {
        _categories = categoriesResponse.data;
        _products = productsResponse.data;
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

  // Get display name for category (just the name, no parent)
  String _getCategoryDisplayName(CategoryModel category) {
    return category.name;
  }

  // Get all categories to display (only parent categories, no subcategories)
  List<CategoryModel> _getAllDisplayCategories() {
    return _categories.where((cat) => cat.parentId == null || cat.parentId!.isEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
      ),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton(
        heroTag: 'tambah_produk',
        onPressed: () async {
          final result = await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => const CreateProductDialog(),
          );
          
          if (result == true && mounted) {
            _loadData(forceRefresh: true);
          }
        },
        backgroundColor: const Color(0xFFEF4444),
        foregroundColor: Colors.white,
        elevation: 2,
        child: const Icon(Icons.add),
        tooltip: 'Buat Produk',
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
                        onPressed: _loadData,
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
                          Text('No categories found', style: TextStyle(color: Colors.grey[600])),
                        ],
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        // Responsive grid - sama seperti tables & vouchers
                        final screenWidth = MediaQuery.of(context).size.width;
                        int crossAxisCount;
                        
                        if (screenWidth > 1200) {
                          crossAxisCount = 8; // Desktop large
                        } else if (screenWidth > 900) {
                          crossAxisCount = 6; // Desktop/Tablet landscape
                        } else if (screenWidth > 600) {
                          crossAxisCount = 4; // Tablet portrait
                        } else {
                          crossAxisCount = 3; // Mobile
                        }
                        
                        // Responsive sizes
                        double fontSize = screenWidth > 600 ? 13 : 12;
                        double badgeFontSize = screenWidth > 600 ? 9 : 8;
                        
                        return GridView.builder(
                          padding: const EdgeInsets.all(8),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            childAspectRatio: 1,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          ),
                          itemCount: _getAllDisplayCategories().length,
                          itemBuilder: (context, index) {
                            final category = _getAllDisplayCategories()[index];
                            // Count products in this category
                            final productCount = _products.where((p) => p.categoryId == category.id).length;
                            final displayName = _getCategoryDisplayName(category);
                            final isSubCategory = category.parentId != null && category.parentId!.isNotEmpty;
                            
                            return InkWell(
                              onTap: () {
                                // Filter products for this category
                                final categoryProducts = _products.where((p) => p.categoryId == category.id).toList();
                                
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => CategoryProductsPage(
                                      category: category,
                                      products: categoryProducts,
                                      allCategories: _categories, // Pass all categories
                                      currencyFormat: currencyFormat,
                                      categoryDisplayName: displayName,
                                      onProductChanged: () {
                                        // Callback when product changed in detail page
                                        _loadData(forceRefresh: true);
                                      },
                                    ),
                                  ),
                                );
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
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    // Icon
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isSubCategory ? Colors.orange[50] : Colors.blue[50],
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        isSubCategory ? Icons.subdirectory_arrow_right : Icons.restaurant_menu,
                                        size: 28,
                                        color: isSubCategory ? Colors.orange[700] : Colors.blue[700],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // Category Name with hierarchy
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      child: Text(
                                        displayName,
                                        style: TextStyle(
                                          fontSize: fontSize - 1,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF1F1F1F),
                                          letterSpacing: -0.3,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    // Product Count Badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isSubCategory ? Colors.orange[100] : Colors.blue[100],
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '$productCount',
                                        style: TextStyle(
                                          fontSize: badgeFontSize,
                                          fontWeight: FontWeight.w600,
                                          color: isSubCategory ? Colors.orange[900] : Colors.blue[900],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
    );
  }
}

class CategoryProductsPage extends StatefulWidget {
  final CategoryModel category;
  final List<Product> products;
  final List<CategoryModel> allCategories; // All categories for finding subcategories
  final NumberFormat currencyFormat;
  final String categoryDisplayName;
  final VoidCallback? onProductChanged;

  const CategoryProductsPage({
    super.key,
    required this.category,
    required this.products,
    required this.allCategories,
    required this.currencyFormat,
    required this.categoryDisplayName,
    this.onProductChanged,
  });

  @override
  State<CategoryProductsPage> createState() => _CategoryProductsPageState();
}

class _CategoryProductsPageState extends State<CategoryProductsPage> with SingleTickerProviderStateMixin {
  late CategoryModel category;
  late List<Product> products;
  List<CategoryModel> subCategories = [];
  late ProductRepository _productRepository;
  TabController? _tabController;
  bool _isLoading = false;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    category = widget.category;
    products = widget.products;
    _productRepository = ProductRepository(DioClient());
    _initializeSubCategories();
  }

  void _initializeSubCategories() {
    // Find subcategories from passed data (no API call needed)
    final subs = widget.allCategories
        .where((cat) => cat.parentId == category.id)
        .toList();
    
    setState(() {
      subCategories = subs;
      // Initialize tab controller: 1 "Semua" tab + subcategory tabs
      _tabController = TabController(
        length: 1 + subCategories.length,
        vsync: this,
      );
      _tabController!.addListener(() {
        if (_tabController!.indexIsChanging) {
          setState(() {
            _selectedTabIndex = _tabController!.index;
          });
        }
      });
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _reloadProducts() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final productsResponse = await _productRepository.getProducts();
      
      // Get products for current category and all its subcategories
      final categoryIds = [category.id, ...subCategories.map((c) => c.id)];
      final filteredProducts = productsResponse.data
          .where((p) => categoryIds.contains(p.categoryId))
          .toList();
      
      setState(() {
        products = filteredProducts;
        _isLoading = false;
      });

      // Notify parent to refresh its cache
      widget.onProductChanged?.call();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Get products for current selected tab
  List<Product> _getFilteredProducts() {
    if (_selectedTabIndex == 0) {
      // "Semua" tab - show all products in this category and subcategories
      final categoryIds = [category.id, ...subCategories.map((c) => c.id)];
      return products.where((p) => categoryIds.contains(p.categoryId)).toList();
    } else {
      // Specific subcategory tab
      final subCategory = subCategories[_selectedTabIndex - 1];
      return products.where((p) => p.categoryId == subCategory.id).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading if tab controller not ready
    if (_tabController == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.categoryDisplayName),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.categoryDisplayName),
        bottom: subCategories.isNotEmpty
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: [
                  const Tab(text: 'Semua'),
                  ...subCategories.map((sub) => Tab(text: sub.name)).toList(),
                ],
              )
            : null,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _getFilteredProducts().isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text(
                        _selectedTabIndex == 0
                            ? 'Tidak ada produk di kategori ini'
                            : 'Tidak ada produk di sub-kategori ini',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ],
                  ),
                )
              : LayoutBuilder(
              builder: (context, constraints) {
                // Responsive grid - sama seperti tables
                final screenWidth = MediaQuery.of(context).size.width;
                int crossAxisCount;
                
                if (screenWidth > 1200) {
                  crossAxisCount = 8; // Desktop large
                } else if (screenWidth > 900) {
                  crossAxisCount = 6; // Desktop/Tablet landscape
                } else if (screenWidth > 600) {
                  crossAxisCount = 4; // Tablet portrait
                } else {
                  crossAxisCount = 3; // Mobile
                }
                
                // Responsive sizes
                double fontSize = screenWidth > 600 ? 13 : 12;
                double badgeFontSize = screenWidth > 600 ? 8 : 7;
                
                return GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: 0.85,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: _getFilteredProducts().length,
                  itemBuilder: (context, index) {
                    final product = _getFilteredProducts()[index];
                    
                    return InkWell(
                      onTap: () async {
                        // Show options dialog on tap
                        final action = await showDialog<String>(
                          context: context,
                          builder: (dialogContext) => SimpleDialog(
                            title: Text(product.name),
                            children: [
                              SimpleDialogOption(
                                onPressed: () => Navigator.pop(dialogContext, 'edit'),
                                child: const Row(
                                  children: [
                                    Icon(Icons.edit, size: 20),
                                    SizedBox(width: 8),
                                    Text('Edit Produk'),
                                  ],
                                ),
                              ),
                              SimpleDialogOption(
                                onPressed: () => Navigator.pop(dialogContext, 'delete'),
                                child: const Row(
                                  children: [
                                    Icon(Icons.delete, size: 20, color: Colors.red),
                                    SizedBox(width: 8),
                                    Text('Hapus Produk', style: TextStyle(color: Colors.red)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                        
                        if (action == 'edit' && mounted) {
                          final result = await showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (dialogContext) => UpdateProductDialog(product: product),
                          );
                          
                          if (result == true && mounted) {
                            _reloadProducts();
                          }
                        } else if (action == 'delete' && mounted) {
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
                              final productRepo = ProductRepository(DioClient());
                              await productRepo.deleteProduct(product.id);
                              
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Produk berhasil dihapus')),
                                );
                                _reloadProducts();
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error: $e')),
                                );
                              }
                            }
                          }
                        }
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
                            // Calculate heights - 70% for image, 30% for info
                            final cardHeight = constraints.maxHeight;
                            final imageHeight = cardHeight * 0.7;
                            
                            return Column(
                              children: [
                                // Product Image - 90% of card height, Full Width
                                if (product.imageUrl != null && product.imageUrl!.isNotEmpty)
                                  ClipRRect(
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                    child: Image.network(
                                      product.imageUrl!,
                                      height: imageHeight,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) {
                                        return Container(
                                          height: imageHeight,
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            color: Colors.grey[300],
                                            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                          ),
                                          child: const Icon(Icons.image, size: 40, color: Colors.grey),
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
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                    ),
                                    child: const Icon(Icons.restaurant_menu, size: 40, color: Colors.grey),
                                  ),
                                // Content Area - Info (remaining 30%)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        // Product Name
                                        Text(
                                          product.name,
                                          style: TextStyle(
                                            fontSize: fontSize - 1,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF1F1F1F),
                                            letterSpacing: -0.3,
                                          ),
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 1),
                                        // Price & Status in one line
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              widget.currencyFormat.format(product.price),
                                              style: TextStyle(
                                                fontSize: fontSize - 2,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF0EA5E9),
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: (product.isAvailable == 1)
                                                    ? const Color(0xFF10B981).withOpacity(0.15)
                                                    : const Color(0xFFEF4444).withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                (product.isAvailable == 1) ? 'Aktif' : 'Off',
                                                style: TextStyle(
                                                  fontSize: badgeFontSize - 1,
                                                  fontWeight: FontWeight.w500,
                                                  color: (product.isAvailable == 1)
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
                );
              },
            ),
    );
  }
}
