class ProductResponse {
  final bool success;
  final String message;
  final List<Product> data;
  final PaginationMetadata? pagination;

  ProductResponse({
    required this.success,
    required this.message,
    required this.data,
    this.pagination,
  });

  factory ProductResponse.fromJson(Map<String, dynamic> json) {
    return ProductResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: json['data'] != null
          ? (json['data'] as List).map((e) => Product.fromJson(e)).toList()
          : [],
      pagination: json['pagination'] != null
          ? PaginationMetadata.fromJson(json['pagination'])
          : null,
    );
  }
}

class PaginationMetadata {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  PaginationMetadata({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory PaginationMetadata.fromJson(Map<String, dynamic> json) {
    return PaginationMetadata(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 25,
      total: json['total'] ?? 0,
      totalPages: json['totalPages'] ?? 0,
    );
  }
}

class Product {
  final String id;
  final String storeId;
  final String categoryId;
  final String? sku;
  final String name;
  final String? description;
  final String imageUrl;
  final num price;
  final num costPrice;
  final bool trackStock;
  final num stockQty;
  final num minStock;
  final bool isAvailable;
  final bool isActive;
  final int sortOrder;
  final String createdAt;
  final String updatedAt;
  final String categoryName;
  final List<VariantGroup> variants;

  Product({
    required this.id,
    required this.storeId,
    required this.categoryId,
    this.sku,
    required this.name,
    this.description,
    required this.imageUrl,
    required this.price,
    required this.costPrice,
    required this.trackStock,
    required this.stockQty,
    required this.minStock,
    required this.isAvailable,
    required this.isActive,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.categoryName,
    required this.variants,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    // Parse variants first
    final variants = json['variants'] != null
        ? (json['variants'] as List)
              .map((e) => VariantGroup.fromJson(e))
              .toList()
        : <VariantGroup>[];

    // Remove duplicate variant groups by ID
    final uniqueVariants = <VariantGroup>[];
    final seenIds = <String>{};
    for (final variant in variants) {
      if (!seenIds.contains(variant.id)) {
        uniqueVariants.add(variant);
        seenIds.add(variant.id);
      }
    }

    return Product(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      categoryId: json['category_id'] ?? '',
      sku: json['sku'],
      name: json['name'] ?? '',
      description: json['description'],
      imageUrl: json['image_url'] ?? '',
      price: _parseNum(json['price']),
      costPrice: _parseNum(json['cost_price']),
      trackStock: json['track_stock'] ?? false,
      stockQty: _parseNum(json['stock_qty']),
      minStock: _parseNum(json['min_stock']),
      isAvailable: json['is_available'] ?? false,
      isActive: json['is_active'] ?? true,
      sortOrder: _parseInt(json['sort_order']),
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
      categoryName: json['category_name'] ?? '',
      variants: uniqueVariants,
    );
  }

  static num _parseNum(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value;
    if (value is String) return num.tryParse(value) ?? 0;
    return 0;
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  // Backward compatibility getters
  int get basePrice => price.toInt();
  int get hpp => costPrice.toInt();
  int get position => sortOrder;
}

class VariantGroup {
  final String id;
  final String productId;
  final String name;
  final bool isRequired;
  final int minSelect;
  final int maxSelect;
  final int sortOrder;
  final String createdAt;
  final String updatedAt;
  final List<VariantOption> options;

  VariantGroup({
    required this.id,
    required this.productId,
    required this.name,
    required this.isRequired,
    required this.minSelect,
    required this.maxSelect,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.options,
  });

  factory VariantGroup.fromJson(Map<String, dynamic> json) {
    // Parse options first
    final options = json['options'] != null
        ? (json['options'] as List)
              .map((e) => VariantOption.fromJson(e))
              .toList()
        : <VariantOption>[];

    // Remove duplicate options by name (handles case where API returns same option with different IDs)
    final uniqueOptions = <VariantOption>[];
    final seenNames = <String>{};
    for (final option in options) {
      if (!seenNames.contains(option.name)) {
        uniqueOptions.add(option);
        seenNames.add(option.name);
      }
    }

    return VariantGroup(
      id: json['id'] ?? '',
      productId: json['product_id'] ?? '',
      name: json['name'] ?? '',
      isRequired: json['is_required'] ?? false,
      minSelect: Product._parseInt(json['min_select']),
      maxSelect: Product._parseInt(json['max_select']),
      sortOrder: Product._parseInt(json['sort_order']),
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
      options: uniqueOptions,
    );
  }
}

class VariantOption {
  final String id;
  final String variantGroupId;
  final String name;
  final num priceAdjustment;
  final bool isDefault;
  final bool isActive;
  final int sortOrder;
  final String createdAt;
  final String updatedAt;

  VariantOption({
    required this.id,
    required this.variantGroupId,
    required this.name,
    required this.priceAdjustment,
    required this.isDefault,
    required this.isActive,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  factory VariantOption.fromJson(Map<String, dynamic> json) {
    return VariantOption(
      id: json['id'] ?? '',
      variantGroupId: json['variant_group_id'] ?? '',
      name: json['name'] ?? '',
      priceAdjustment: Product._parseNum(json['price_adjustment']),
      isDefault: json['is_default'] ?? false,
      isActive: json['is_active'] ?? true,
      sortOrder: Product._parseInt(json['sort_order']),
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
    );
  }
}
