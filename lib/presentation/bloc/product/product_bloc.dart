import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../core/services/cache_service.dart';
import '../../../data/models/product/product_response.dart';
import 'product_event.dart';
import 'product_state.dart';

class ProductBloc extends Bloc<ProductEvent, ProductState> {
  final ProductRepository _productRepository;
  final CacheService _cacheService;

  ProductBloc(this._productRepository, this._cacheService)
    : super(ProductInitial()) {
    on<LoadProducts>(_onLoadProducts);
    on<CreateProduct>(_onCreateProduct);
    on<UpdateProduct>(_onUpdateProduct);
  }

  Future<void> _onLoadProducts(
    LoadProducts event,
    Emitter<ProductState> emit,
  ) async {
    emit(ProductLoading());
    try {
      // Try cache first ONLY if no search/filter is applied
      if (event.search == null) {
        final cached = await _cacheService.getCachedProducts();
        if (cached != null) {
          debugPrint('✅ Using cached products (instant load)');
          final cachedList = jsonDecode(cached) as List;
          final products = cachedList.map((item) {
            return _productFromJson(item as Map<String, dynamic>);
          }).toList();
          emit(ProductLoaded(products));

          // Background refresh if online
          _refreshProductsInBackground(emit);
          return;
        }
      }

      // No cache or search applied - fetch from server
      debugPrint('📡 Fetching from API (search: ${event.search})...');
      final response = await _productRepository.getProducts(
        page: event.page,
        limit: event.limit,
        search: event.search,
      );

      // Convert Product objects to JSON-serializable format
      final productsJson = response.data.map((product) {
        return {
          'id': product.id,
          'store_id': product.storeId,
          'category_id': product.categoryId,
          'sku': product.sku,
          'name': product.name,
          'description': product.description,
          'image_url': product.imageUrl,
          'price': product.price,
          'cost_price': product.costPrice,
          'track_stock': product.trackStock,
          'stock_qty': product.stockQty,
          'min_stock': product.minStock,
          'is_available': product.isAvailable,
          'is_active': product.isActive,
          'sort_order': product.sortOrder,
          'created_at': product.createdAt,
          'updated_at': product.updatedAt,
          'category_name': product.categoryName,
          'variants': product.variants.map((v) {
            return {
              'id': v.id,
              'product_id': v.productId,
              'name': v.name,
              'is_required': v.isRequired,
              'min_select': v.minSelect,
              'max_select': v.maxSelect,
              'sort_order': v.sortOrder,
              'created_at': v.createdAt,
              'updated_at': v.updatedAt,
              'options': v.options.map((o) {
                return {
                  'id': o.id,
                  'variant_group_id': o.variantGroupId,
                  'name': o.name,
                  'price_adjustment': o.priceAdjustment,
                  'is_default': o.isDefault,
                  'is_active': o.isActive,
                  'sort_order': o.sortOrder,
                  'created_at': o.createdAt,
                  'updated_at': o.updatedAt,
                };
              }).toList(),
            };
          }).toList(),
        };
      }).toList();

      // Cache the result as JSON string
      await _cacheService.cacheProducts(jsonEncode(productsJson));

      emit(ProductLoaded(response.data));
    } catch (e) {
      debugPrint('❌ Error loading products: $e');

      // Fallback to cache if available (even if stale)
      final cachedFallback = await _cacheService.getCachedProducts(
        maxAge: Duration(days: 30),
      );
      if (cachedFallback != null) {
        debugPrint('⚠️ Using stale cached products as fallback');
        final cachedList = jsonDecode(cachedFallback) as List;
        // Convert back to Product objects
        final products = cachedList.map((item) {
          return _productFromJson(item as Map<String, dynamic>);
        }).toList();
        emit(ProductLoaded(products));
      } else {
        emit(ProductError(e.toString()));
      }
    }
  }

  void _refreshProductsInBackground(Emitter<ProductState> emit) {
    Future.delayed(const Duration(seconds: 1), () async {
      try {
        final response = await _productRepository.getProducts();

        // Convert to JSON-serializable format
        final productsJson = response.data.map((product) {
          return {
            'id': product.id,
            'store_id': product.storeId,
            'category_id': product.categoryId,
            'sku': product.sku,
            'name': product.name,
            'description': product.description,
            'image_url': product.imageUrl,
            'price': product.price,
            'cost_price': product.costPrice,
            'track_stock': product.trackStock,
            'stock_qty': product.stockQty,
            'min_stock': product.minStock,
            'is_available': product.isAvailable,
            'is_active': product.isActive,
            'sort_order': product.sortOrder,
            'created_at': product.createdAt,
            'updated_at': product.updatedAt,
            'category_name': product.categoryName,
            'variants': product.variants.map((v) {
              return {
                'id': v.id,
                'product_id': v.productId,
                'name': v.name,
                'is_required': v.isRequired,
                'min_select': v.minSelect,
                'max_select': v.maxSelect,
                'sort_order': v.sortOrder,
                'created_at': v.createdAt,
                'updated_at': v.updatedAt,
                'options': v.options.map((o) {
                  return {
                    'id': o.id,
                    'variant_group_id': o.variantGroupId,
                    'name': o.name,
                    'price_adjustment': o.priceAdjustment,
                    'is_default': o.isDefault,
                    'is_active': o.isActive,
                    'sort_order': o.sortOrder,
                    'created_at': o.createdAt,
                    'updated_at': o.updatedAt,
                  };
                }).toList(),
              };
            }).toList(),
          };
        }).toList();

        await _cacheService.cacheProducts(jsonEncode(productsJson));
        emit(ProductLoaded(response.data));
        debugPrint('✅ Background refresh completed');
      } catch (e) {
        debugPrint('⚠️ Background refresh failed: $e');
      }
    });
  }

  // Helper to convert JSON back to Product object
  Product _productFromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      categoryId: json['category_id'] ?? '',
      sku: json['sku'],
      name: json['name'] ?? '',
      description: json['description'],
      imageUrl: json['image_url'] ?? '',
      price: json['price'] ?? 0,
      costPrice: json['cost_price'] ?? 0,
      trackStock: json['track_stock'] ?? false,
      stockQty: json['stock_qty'] ?? 0,
      minStock: json['min_stock'] ?? 0,
      isAvailable: json['is_available'] ?? false,
      isActive: json['is_active'] ?? true,
      sortOrder: json['sort_order'] ?? 0,
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
      categoryName: json['category_name'] ?? '',
      variants: json['variants'] != null
          ? (json['variants'] as List).map((v) {
              return VariantGroup(
                id: v['id'] ?? '',
                productId: v['product_id'] ?? '',
                name: v['name'] ?? '',
                isRequired: v['is_required'] ?? false,
                minSelect: v['min_select'] ?? 0,
                maxSelect: v['max_select'] ?? 0,
                sortOrder: v['sort_order'] ?? 0,
                createdAt: v['created_at'] ?? '',
                updatedAt: v['updated_at'] ?? '',
                options: v['options'] != null
                    ? (v['options'] as List).map((o) {
                        return VariantOption(
                          id: o['id'] ?? '',
                          variantGroupId: o['variant_group_id'] ?? '',
                          name: o['name'] ?? '',
                          priceAdjustment: o['price_adjustment'] ?? 0,
                          isDefault: o['is_default'] ?? false,
                          isActive: o['is_active'] ?? true,
                          sortOrder: o['sort_order'] ?? 0,
                          createdAt: o['created_at'] ?? '',
                          updatedAt: o['updated_at'] ?? '',
                        );
                      }).toList()
                    : [],
              );
            }).toList()
          : [],
    );
  }

  Future<void> _onCreateProduct(
    CreateProduct event,
    Emitter<ProductState> emit,
  ) async {
    emit(ProductCreating());
    try {
      await _productRepository.createProduct(
        event.productData,
        event.imagePath,
      );
      emit(ProductCreated());
    } catch (e) {
      emit(ProductCreateError(e.toString()));
    }
  }

  Future<void> _onUpdateProduct(
    UpdateProduct event,
    Emitter<ProductState> emit,
  ) async {
    emit(ProductCreating());
    try {
      await _productRepository.updateProduct(
        event.id,
        event.productData,
        event.imagePath,
      );
      emit(ProductCreated());
    } catch (e) {
      emit(ProductCreateError(e.toString()));
    }
  }
}
