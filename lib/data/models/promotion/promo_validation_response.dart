class PromoValidationResponse {
  final bool success;
  final String message;
  final PromoValidation? data;

  PromoValidationResponse({
    required this.success,
    required this.message,
    this.data,
  });

  factory PromoValidationResponse.fromJson(Map<String, dynamic> json) {
    return PromoValidationResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: json['data'] != null ? PromoValidation.fromJson(json['data']) : null,
    );
  }
}

class PromoValidation {
  final String id;
  final String name;
  final String description;
  final String discountType; // percent or fixed
  final double discountValue;
  final int maxDiscount;
  final String promoCode;
  final Map<String, dynamic>? bundle; // Bundle information

  PromoValidation({
    required this.id,
    required this.name,
    required this.description,
    required this.discountType,
    required this.discountValue,
    required this.maxDiscount,
    required this.promoCode,
    this.bundle,
  });

  factory PromoValidation.fromJson(Map<String, dynamic> json) {
    return PromoValidation(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      discountType: json['discount_type'] ?? '',
      discountValue: (json['discount_value'] ?? 0).toDouble(),
      maxDiscount: json['max_discount'] ?? 0,
      promoCode: json['promo_code'] ?? '',
      bundle: json['bundle'] as Map<String, dynamic>?,
    );
  }

  // Calculate discount amount based on subtotal
  int calculateDiscount(double subtotal) {
    // Bundle promos don't use traditional discount calculation
    if (bundle != null) return 0;
    
    if (discountType == 'percent') {
      final discount = subtotal * (discountValue / 100);
      return discount > maxDiscount ? maxDiscount : discount.toInt();
    } else {
      // fixed discount
      return discountValue.toInt();
    }
  }

  // Check if this is a bundle promotion
  bool get isBundle => bundle != null;

  // Get bundle product ID
  String? get bundleProductId => bundle?['product_id'] as String?;

  // Get required quantity for bundle
  int get bundleRequiredQty => bundle?['required_qty'] as int? ?? 1;

  // Get bundle price
  double get bundlePrice => (bundle?['bundle_price'] as num?)?.toDouble() ?? 0.0;

  // Check if bundle should be auto-added
  bool get bundleAutoAdd => bundle?['auto_add'] as bool? ?? false;

  // Get max bundles per order
  int get maxBundlesPerOrder => bundle?['max_bundles_per_order'] as int? ?? 1;
}
