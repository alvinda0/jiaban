class CategoryProduct {
  final String id;
  final String storeId;
  final String name;
  final String description;
  final String imageUrl;
  final num basePrice;
  final num hpp;
  final bool isAvailable;
  final int position;

  CategoryProduct({
    required this.id,
    required this.storeId,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.basePrice,
    required this.hpp,
    required this.isAvailable,
    required this.position,
  });

  factory CategoryProduct.fromJson(Map<String, dynamic> json) {
    return CategoryProduct(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      imageUrl: json['image_url'] ?? '',
      basePrice: json['base_price'] ?? 0,
      hpp: json['hpp'] ?? 0,
      isAvailable: json['is_available'] ?? false,
      position: CategoryModel._parseIntValue(json['position']),
    );
  }
}

class CategoryModel {
  final String id;
  final String storeId;
  final String? parentId;
  final String name;
  final int sortOrder;
  final bool isActive;
  final String createdAt;
  final String updatedAt;
  final List<CategoryModel>? children;
  final List<CategoryProduct> products;

  CategoryModel({
    required this.id,
    required this.storeId,
    this.parentId,
    required this.name,
    required this.sortOrder,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.children,
    required this.products,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      parentId: json['parent_id'],
      name: json['name'] ?? '',
      sortOrder: _parseIntValue(json['sort_order']),
      isActive: _parseBoolValue(json['is_active']),
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
      children: (json['children'] as List<dynamic>?)
              ?.map((item) => CategoryModel.fromJson(item))
              .toList(),
      products: (json['products'] as List<dynamic>?)
              ?.map((item) => CategoryProduct.fromJson(item))
              .toList() ??
          [],
    );
  }

  static int _parseIntValue(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static bool _parseBoolValue(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is int) return value == 1;
    if (value is String) return value == '1' || value.toLowerCase() == 'true';
    return false;
  }

  // Backward compatibility
  int get position => sortOrder;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'store_id': storeId,
      'parent_id': parentId,
      'name': name,
      'sort_order': sortOrder,
      'is_active': isActive,
      'created_at': createdAt,
      'updated_at': updatedAt,
      if (children != null) 'children': children!.map((c) => c.toJson()).toList(),
      'products': products.map((p) => p.toJson()).toList(),
    };
  }
  
  // Helper for legacy position field
  static int _parsePosition(dynamic value) => _parseIntValue(value);
}

extension CategoryProductJson on CategoryProduct {
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'store_id': storeId,
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'base_price': basePrice,
      'hpp': hpp,
      'is_available': isAvailable,
      'position': position,
    };
  }
}
