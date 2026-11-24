class VoucherModel {
  final String id;
  final String? storeId;
  final String? storeName;
  final String code;
  final String name;
  final String? description;
  final String type; // 'discount' or 'bundle'
  final String? discountType; // 'percentage' or 'fixed'
  final double? discountValue;
  final String? bundleProductId;
  final String? bundleProductName;
  final int? bundleQty;
  final double? bundlePrice;
  final double? minPurchase;
  final double? maxDiscount;
  final int? usageLimit;
  final int usageCount;
  final int? usagePerUser;
  final String validFrom;
  final String validUntil;
  final int isActive;
  final String createdAt;

  VoucherModel({
    required this.id,
    this.storeId,
    this.storeName,
    required this.code,
    required this.name,
    this.description,
    required this.type,
    this.discountType,
    this.discountValue,
    this.bundleProductId,
    this.bundleProductName,
    this.bundleQty,
    this.bundlePrice,
    this.minPurchase,
    this.maxDiscount,
    this.usageLimit,
    required this.usageCount,
    this.usagePerUser,
    required this.validFrom,
    required this.validUntil,
    required this.isActive,
    required this.createdAt,
  });

  factory VoucherModel.fromJson(Map<String, dynamic> json) {
    return VoucherModel(
      id: json['id'] as String,
      storeId: json['store_id'] as String?,
      storeName: json['store_name'] as String?,
      code: json['code'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      type: json['type'] as String,
      discountType: json['discount_type'] as String?,
      discountValue: _parseDouble(json['discount_value']),
      bundleProductId: json['bundle_product_id'] as String?,
      bundleProductName: json['bundle_product_name'] as String?,
      bundleQty: _parseInt(json['bundle_qty']),
      bundlePrice: _parseDouble(json['bundle_price']),
      minPurchase: _parseDouble(json['min_purchase']),
      maxDiscount: _parseDouble(json['max_discount']),
      usageLimit: _parseInt(json['usage_limit']),
      usageCount: _parseInt(json['usage_count']) ?? 0,
      usagePerUser: _parseInt(json['usage_per_user']),
      validFrom: json['valid_from'] as String,
      validUntil: json['valid_until'] as String,
      isActive: _parseInt(json['is_active']) ?? 1,
      createdAt: json['created_at'] as String,
    );
  }

  // Helper methods untuk parsing yang aman
  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'store_id': storeId,
      'store_name': storeName,
      'code': code,
      'name': name,
      'description': description,
      'type': type,
      'discount_type': discountType,
      'discount_value': discountValue,
      'bundle_product_id': bundleProductId,
      'bundle_product_name': bundleProductName,
      'bundle_qty': bundleQty,
      'bundle_price': bundlePrice,
      'min_purchase': minPurchase,
      'max_discount': maxDiscount,
      'usage_limit': usageLimit,
      'usage_count': usageCount,
      'usage_per_user': usagePerUser,
      'valid_from': validFrom,
      'valid_until': validUntil,
      'is_active': isActive,
      'created_at': createdAt,
    };
  }

  VoucherModel copyWith({
    String? id,
    String? storeId,
    String? storeName,
    String? code,
    String? name,
    String? description,
    String? type,
    String? discountType,
    double? discountValue,
    String? bundleProductId,
    String? bundleProductName,
    int? bundleQty,
    double? bundlePrice,
    double? minPurchase,
    double? maxDiscount,
    int? usageLimit,
    int? usageCount,
    int? usagePerUser,
    String? validFrom,
    String? validUntil,
    int? isActive,
    String? createdAt,
  }) {
    return VoucherModel(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      code: code ?? this.code,
      name: name ?? this.name,
      description: description ?? this.description,
      type: type ?? this.type,
      discountType: discountType ?? this.discountType,
      discountValue: discountValue ?? this.discountValue,
      bundleProductId: bundleProductId ?? this.bundleProductId,
      bundleProductName: bundleProductName ?? this.bundleProductName,
      bundleQty: bundleQty ?? this.bundleQty,
      bundlePrice: bundlePrice ?? this.bundlePrice,
      minPurchase: minPurchase ?? this.minPurchase,
      maxDiscount: maxDiscount ?? this.maxDiscount,
      usageLimit: usageLimit ?? this.usageLimit,
      usageCount: usageCount ?? this.usageCount,
      usagePerUser: usagePerUser ?? this.usagePerUser,
      validFrom: validFrom ?? this.validFrom,
      validUntil: validUntil ?? this.validUntil,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
