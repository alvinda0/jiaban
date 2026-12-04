import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../bloc/product/product_bloc.dart';
import '../../../bloc/product/product_event.dart';
import '../../../bloc/product/product_state.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/providers/language_provider.dart';
import '../../../../core/services/cache_service.dart';
import '../../../../data/models/product/product_response.dart';
import 'category_products_order_page.dart';

class ProductsSection extends StatefulWidget {
  final Function(Product, {Map<String, String>? selectedVariants}) onAddToCart;
  final Function(String) onRemoveFromCart;

  const ProductsSection({
    super.key,
    required this.onAddToCart,
    required this.onRemoveFromCart,
  });

  @override
  State<ProductsSection> createState() => _ProductsSectionState();
}

class _ProductsSectionState extends State<ProductsSection> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// Pre-cache all product image URLs
  Future<void> _cacheProductImages(List<Product> products) async {
    try {
      final cacheService = context.read<CacheService>();
      final imageUrls = <String, String>{};

      for (var product in products) {
        if (product.imageUrl.isNotEmpty &&
            product.imageUrl.startsWith('http')) {
          imageUrls[product.id] = product.imageUrl;
        }
      }

      if (imageUrls.isNotEmpty) {
        await cacheService.cacheProductImageUrls(imageUrls);
        debugPrint(
          '📷 Pre-cached ${imageUrls.length} product image URLs in ProductsSection',
        );
      }
    } catch (e) {
      debugPrint('❌ Error pre-caching product images: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );

    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;

        return Container(
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: Colors.grey[300]!)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.get('products', locale),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: AppLocalizations.get(
                          'search_products',
                          locale,
                        ),
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () async {
                                  _searchController.clear();
                                  if (mounted) {
                                    // Clear cache sebelum load default products
                                    final cacheService = context
                                        .read<CacheService>();
                                    await cacheService.clear('products_cache');

                                    context.read<ProductBloc>().add(
                                      const LoadProducts(),
                                    );
                                  }
                                  setState(() {});
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      onChanged: (value) {
                        setState(() {});
                        _searchDebounce?.cancel();
                        _searchDebounce = Timer(
                          const Duration(milliseconds: 300),
                          () {
                            if (mounted) {
                              context.read<ProductBloc>().add(
                                LoadProducts(
                                  search: value.isEmpty ? null : value,
                                ),
                              );
                            }
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: BlocBuilder<ProductBloc, ProductState>(
                  builder: (context, state) {
                    if (state is ProductLoading) {
                      return const Center(child: CircularProgressIndicator());
                    } else if (state is ProductLoaded) {
                      if (state.products.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                AppLocalizations.get('no_products', locale),
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        );
                      }

                      // Pre-cache all product image URLs
                      _cacheProductImages(state.products);

                      final Map<String, List<Product>> productsByCategory = {};
                      for (var product in state.products) {
                        if (!productsByCategory.containsKey(
                          product.categoryName,
                        )) {
                          productsByCategory[product.categoryName] = [];
                        }
                        productsByCategory[product.categoryName]!.add(product);
                      }

                      final sortedCategories = productsByCategory.keys.toList()
                        ..sort();

                      return GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              childAspectRatio: 1.0,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                            ),
                        itemCount: sortedCategories.length,
                        itemBuilder: (context, index) {
                          final categoryName = sortedCategories[index];
                          final products = productsByCategory[categoryName]!;

                          return InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      CategoryProductsOrderPage(
                                        categoryName: categoryName,
                                        products: products,
                                        currencyFormat: currencyFormat,
                                        onAddToCart: widget.onAddToCart,
                                        onRemoveFromCart:
                                            widget.onRemoveFromCart,
                                      ),
                                ),
                              );
                            },
                            child: Card(
                              elevation: 1,
                              color: Colors.grey[50],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: Colors.grey[200]!,
                                  width: 1,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.blue[50],
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Icon(
                                        Icons.restaurant_menu,
                                        size: 24,
                                        color: Colors.blue[700],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Flexible(
                                      child: Text(
                                        categoryName,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${products.length} produk',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    }
                    return const SizedBox();
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
