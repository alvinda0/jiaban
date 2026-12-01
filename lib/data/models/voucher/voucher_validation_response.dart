class VoucherValidationResponse {
  final bool success;
  final String message;
  final VoucherValidationData? data;

  VoucherValidationResponse({
    required this.success,
    required this.message,
    this.data,
  });

  factory VoucherValidationResponse.fromJson(Map<String, dynamic> json) {
    return VoucherValidationResponse(
      success: json['success'] as bool? ?? false,
      message: json['message'] as String? ?? '',
      data: json['data'] != null
          ? VoucherValidationData.fromJson(json['data'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {'success': success, 'message': message, 'data': data?.toJson()};
  }
}

class VoucherValidationData {
  final VoucherInfo voucher;
  final num discount; // Discount amount in IDR (int or double)
  final int applicableItemsCount; // Number of items that qualify for discount
  final num
  applicableSubtotal; // Subtotal of items that qualify (int or double)
  final bool bundleApplied;
  final int bundleItemCount;
  final num finalTotal; // Total after discount (int or double)

  VoucherValidationData({
    required this.voucher,
    required this.discount,
    required this.applicableItemsCount,
    required this.applicableSubtotal,
    required this.bundleApplied,
    required this.bundleItemCount,
    required this.finalTotal,
  });

  factory VoucherValidationData.fromJson(Map<String, dynamic> json) {
    return VoucherValidationData(
      voucher: VoucherInfo.fromJson(json['voucher']),
      discount: _parseNum(json['discount']) ?? 0,
      applicableItemsCount: _parseInt(json['applicable_items_count']) ?? 0,
      applicableSubtotal: _parseNum(json['applicable_subtotal']) ?? 0,
      bundleApplied: json['bundleApplied'] as bool? ?? false,
      bundleItemCount: _parseInt(json['bundleItemCount']) ?? 0,
      finalTotal: _parseNum(json['finalTotal']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'voucher': voucher.toJson(),
      'discount': discount,
      'applicable_items_count': applicableItemsCount,
      'applicable_subtotal': applicableSubtotal,
      'bundleApplied': bundleApplied,
      'bundleItemCount': bundleItemCount,
      'finalTotal': finalTotal,
    };
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static num? _parseNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }
}

class VoucherInfo {
  final String id;
  final String code;
  final String name;
  final String type; // 'discount', 'bundle', etc
  final String discountType; // 'percentage', 'fixed', etc
  final String? bundleProductId;
  final int? bundleQty;
  final String scopeType; // 'category', 'product', 'global', etc
  final List<ScopeInfo>
  scopeInfo; // Category/product info that voucher applies to

  VoucherInfo({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.discountType,
    this.bundleProductId,
    this.bundleQty,
    required this.scopeType,
    required this.scopeInfo,
  });

  factory VoucherInfo.fromJson(Map<String, dynamic> json) {
    final scopeInfoList = json['scope_info'] as List<dynamic>? ?? [];
    return VoucherInfo(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      discountType: json['discount_type'] as String? ?? '',
      bundleProductId: json['bundle_product_id'] as String?,
      bundleQty: json['bundle_qty'] as int?,
      scopeType: json['scope_type'] as String? ?? '',
      scopeInfo: scopeInfoList
          .map((item) => ScopeInfo.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'type': type,
      'discount_type': discountType,
      'bundle_product_id': bundleProductId,
      'bundle_qty': bundleQty,
      'scope_type': scopeType,
      'scope_info': scopeInfo.map((info) => info.toJson()).toList(),
    };
  }
}

class ScopeInfo {
  final String id;
  final String name;

  ScopeInfo({required this.id, required this.name});

  factory ScopeInfo.fromJson(Map<String, dynamic> json) {
    return ScopeInfo(id: json['id'] as String, name: json['name'] as String);
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'name': name};
  }
}
