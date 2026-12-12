import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/cache_service.dart';
import '../../../../data/models/product/product_response.dart';
import '../../../widgets/optimized_product_card.dart';

class CategoryProductsOrderPage extends StatefulWidget {
  final String categoryName;
  final List<Product> products;
  final NumberFormat currencyFormat;
  final Function(Product, {Map<String, String>? selectedVariants}) onAddToCart;
  final Function(String) onRemoveFromCart;

  const CategoryProductsOrderPage({
    super.key,
    required this.categoryName,
    required this.products,
    required this.currencyFormat,
    required this.onAddToCart,
    required this.onRemoveFromCart,
  });

  @override
  State<CategoryProductsOrderPage> createState() =>
      _CategoryProductsOrderPageState();
}

class _CategoryProductsOrderPageState extends State<CategoryProductsOrderPage>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  final Map<String, int> _localCart = {};
  TabController? _tabController;
  List<String> subCategoryNames = [];
  int _selectedTabIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _initializeSubCategories();
    _cacheProductImages();
  }

  /// Pre-cache all product image URLs
  Future<void> _cacheProductImages() async {
    try {
      final cacheService = context.read<CacheService>();
      final imageUrls = <String, String>{};

      for (var product in widget.products) {
        if (product.imageUrl.isNotEmpty &&
            product.imageUrl.startsWith('http')) {
          imageUrls[product.id] = product.imageUrl;
        }
      }

      if (imageUrls.isNotEmpty) {
        await cacheService.cacheProductImageUrls(imageUrls);
        debugPrint(
          '📷 Pre-cached ${imageUrls.length} product image URLs for category: ${widget.categoryName}',
        );
      }
    } catch (e) {
      debugPrint('❌ Error pre-caching product images: $e');
    }
  }

  void _initializeSubCategories() {
    // Extract subcategories from product categoryName
    // Format bisa jadi: "Sate - Daging", "Sate - Seafood", atau "Sate" (tanpa sub)
    final subCategories = <String>{};

    for (var product in widget.products) {
      final parts = product.categoryName.split(' - ');
      if (parts.length > 1) {
        // Ada sub-kategori (format: "Parent - Sub")
        subCategories.add(parts[1].trim());
      }
    }

    setState(() {
      subCategoryNames = subCategories.toList()..sort();

      // Only create tabs if there are subcategories
      if (subCategoryNames.isNotEmpty) {
        _tabController = TabController(
          length: 1 + subCategoryNames.length, // 1 for "Semua" + subcategories
          vsync: this,
        );
        _tabController!.addListener(() {
          if (_tabController!.indexIsChanging) {
            setState(() {
              _selectedTabIndex = _tabController!.index;
            });
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController?.dispose();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true; // Keep state saat tab switch

  List<Product> _getFilteredProducts() {
    List<Product> products;

    if (_tabController == null || _selectedTabIndex == 0) {
      // No tabs or "Semua" tab - show all products
      products = widget.products;
    } else {
      // Specific subcategory tab
      final subCategoryName = subCategoryNames[_selectedTabIndex - 1];
      products = widget.products.where((p) {
        // Check if categoryName ends with " - SubCategoryName"
        return p.categoryName.endsWith(' - $subCategoryName');
      }).toList();
    }

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      products = products.where((p) {
        return p.name.toLowerCase().contains(_searchQuery.toLowerCase());
      }).toList();
    }

    return products;
  }

  void _handleAddToCart(
    Product product, {
    Map<String, String>? selectedVariants,
  }) {
    setState(() {
      _localCart[product.id] = (_localCart[product.id] ?? 0) + 1;
    });
    widget.onAddToCart(product, selectedVariants: selectedVariants);
  }

  void _showVariantDialog(Product product) {
    // Selected variants for each group
    final Map<String, String?> selectedVariants = {};
    int quantity = 1; // Add quantity state

    // Filter out duplicate variant groups (keep only first occurrence)
    final uniqueVariants = product.variants
        .fold<Map<String, VariantGroup>>({}, (uniqueGroups, group) {
          // Use group ID as key to automatically deduplicate
          if (!uniqueGroups.containsKey(group.id)) {
            uniqueGroups[group.id] = group;
          }
          return uniqueGroups;
        })
        .values
        .toList();

    // Initialize with default selections (using unique variants only)
    for (var group in uniqueVariants) {
      // Find default option
      final defaultOption = group.options.firstWhere(
        (o) => o.isDefault,
        orElse: () => group.options.first,
      );
      selectedVariants[group.id] = defaultOption.id;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          // Filter out duplicate variant groups (keep only first occurrence)
          final uniqueVariants = product.variants
              .fold<Map<String, VariantGroup>>({}, (uniqueGroups, group) {
                // Use group ID as key to automatically deduplicate
                if (!uniqueGroups.containsKey(group.id)) {
                  uniqueGroups[group.id] = group;
                }
                return uniqueGroups;
              })
              .values
              .toList();

          // Calculate total price with variant adjustments (using unique variants only)
          num totalPrice = product.basePrice;
          for (var group in uniqueVariants) {
            final selectedOptionId = selectedVariants[group.id];
            if (selectedOptionId != null) {
              final option = group.options.firstWhere(
                (o) => o.id == selectedOptionId,
              );
              totalPrice += option.priceAdjustment;
            }
          }

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(dialogContext),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  // Variant groups
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Filter out duplicate variant groups (keep only first occurrence)
                          ...product.variants
                              .fold<Map<String, VariantGroup>>({}, (
                                uniqueGroups,
                                group,
                              ) {
                                // Use group ID as key to automatically deduplicate
                                if (!uniqueGroups.containsKey(group.id)) {
                                  uniqueGroups[group.id] = group;
                                }
                                return uniqueGroups;
                              })
                              .values
                              .toList()
                              .map((group) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        group.name.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...group.options
                                          .fold<Map<String, VariantOption>>(
                                            {},
                                            (uniqueOptions, option) {
                                              // Use option name as key to deduplicate by name
                                              // This handles cases where API returns same option with different IDs
                                              final key = option.name;
                                              if (!uniqueOptions.containsKey(
                                                key,
                                              )) {
                                                uniqueOptions[key] = option;
                                              }
                                              return uniqueOptions;
                                            },
                                          )
                                          .values
                                          .toList()
                                          .map((option) {
                                            final isSelected =
                                                selectedVariants[group.id] ==
                                                option.id;

                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 8,
                                              ),
                                              child: InkWell(
                                                onTap: option.isActive
                                                    ? () {
                                                        setDialogState(() {
                                                          selectedVariants[group
                                                                  .id] =
                                                              option.id;
                                                        });
                                                      }
                                                    : null,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: 12,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: isSelected
                                                        ? Colors.red.shade50
                                                        : Colors.grey.shade100,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    border: Border.all(
                                                      color: isSelected
                                                          ? Colors.red
                                                          : Colors.transparent,
                                                      width: 2,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          option.name,
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            color:
                                                                option.isActive
                                                                ? Colors.black
                                                                : Colors.grey,
                                                            fontWeight:
                                                                isSelected
                                                                ? FontWeight
                                                                      .w600
                                                                : FontWeight
                                                                      .normal,
                                                          ),
                                                        ),
                                                      ),
                                                      if (option
                                                              .priceAdjustment !=
                                                          0)
                                                        Text(
                                                          '+${widget.currencyFormat.format(option.priceAdjustment)}',
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: Colors
                                                                .grey[600],
                                                            fontWeight:
                                                                isSelected
                                                                ? FontWeight
                                                                      .w600
                                                                : FontWeight
                                                                      .normal,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          })
                                          .toList(),
                                    ],
                                  ),
                                );
                              })
                              .toList(),
                          // Quantity selector
                          const SizedBox(height: 8),
                          const Text(
                            'QUANTITY',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: quantity > 1
                                      ? () {
                                          setDialogState(() {
                                            quantity--;
                                          });
                                        }
                                      : null,
                                  icon: const Icon(Icons.remove, size: 20),
                                  padding: const EdgeInsets.all(8),
                                  constraints: const BoxConstraints(),
                                  style: IconButton.styleFrom(
                                    backgroundColor: quantity > 1
                                        ? Colors.grey[100]
                                        : Colors.grey[200],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                  ),
                                  child: Text(
                                    '$quantity',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setDialogState(() {
                                      quantity++;
                                    });
                                  },
                                  icon: const Icon(Icons.add, size: 20),
                                  padding: const EdgeInsets.all(8),
                                  constraints: const BoxConstraints(),
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.red,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  // Footer buttons
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(color: Colors.grey.shade400),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              // Convert nullable map to non-nullable for passing
                              final Map<String, String> variantsToPass = {};
                              selectedVariants.forEach((key, value) {
                                if (value != null) {
                                  variantsToPass[key] = value;
                                }
                              });

                              // Add to cart with variants multiple times based on quantity
                              for (int i = 0; i < quantity; i++) {
                                _handleAddToCart(
                                  product,
                                  selectedVariants: variantsToPass,
                                );
                              }
                              Navigator.pop(dialogContext);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Add to Cart',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleRemoveFromCart(Product product) {
    if ((_localCart[product.id] ?? 0) > 0) {
      setState(() {
        _localCart[product.id] = _localCart[product.id]! - 1;
        if (_localCart[product.id] == 0) {
          _localCart.remove(product.id);
        }
      });
      widget.onRemoveFromCart(product.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Important untuk AutomaticKeepAliveClientMixin

    final filteredProducts = _getFilteredProducts();
    final sortedProducts = List<Product>.from(filteredProducts);
    sortedProducts.sort((a, b) {
      // Check if stock qty is 0 or less (sold out)
      final aIsSoldOut = a.stockQty <= 0;
      final bIsSoldOut = b.stockQty <= 0;

      // Sort: available products first, sold out last
      if (aIsSoldOut != bIsSoldOut) {
        return aIsSoldOut ? 1 : -1;
      }

      // If both same availability status, check isAvailable flag
      if (a.isAvailable && !b.isAvailable) return -1;
      if (!a.isAvailable && b.isAvailable) return 1;

      return a.name.compareTo(b.name);
    });

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Expanded(child: Text(widget.categoryName)),
            const SizedBox(width: 8),
            SizedBox(
              width: 300,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Cari masakan...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  isDense: true,
                ),
                style: const TextStyle(fontSize: 14),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
            ),
          ],
        ),
        bottom: _tabController != null
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: [
                  const Tab(text: 'Semua'),
                  ...subCategoryNames.map((name) => Tab(text: name)).toList(),
                ],
              )
            : null,
      ),
      body: _buildProductGrid(sortedProducts),
    );
  }

  Widget _buildProductGrid(List<Product> products) {
    if (products.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'Tidak ada produk dalam kategori ini',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        int crossAxisCount;

        if (screenWidth > 1200) {
          crossAxisCount = 6;
        } else if (screenWidth > 900) {
          crossAxisCount = 5;
        } else if (screenWidth > 600) {
          crossAxisCount = 4;
        } else {
          crossAxisCount = 3;
        }

        return GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 1.0,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: products.length,
          itemBuilder: (context, index) {
            final product = products[index];
            final quantity = _localCart[product.id] ?? 0;

            // Use RepaintBoundary untuk isolate rendering
            return RepaintBoundary(
              child: OptimizedProductCard(
                productId: product.id,
                productName: product.name,
                imageUrl: product.imageUrl,
                price: product.basePrice,
                isAvailable: product.isAvailable,
                stockQty: product.stockQty,
                quantity: quantity,
                onAdd: () {
                  if (product.variants.isNotEmpty) {
                    _showVariantDialog(product);
                  } else {
                    _handleAddToCart(product);
                  }
                },
                onRemove: () => _handleRemoveFromCart(product),
              ),
            );
          },
        );
      },
    );
  }
}
