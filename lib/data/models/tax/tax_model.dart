class TaxRule {
  final String id;
  final String storeId;
  final String code; // 'PB1' or 'SC'
  final String name;
  final double rate;
  final int applyDineIn;
  final int applyTakeAway;
  final int applyDelivery;
  final int includeScInBase;
  final int isActive;
  final String createdAt;
  final String updatedAt;

  TaxRule({
    required this.id,
    required this.storeId,
    required this.code,
    required this.name,
    required this.rate,
    required this.applyDineIn,
    required this.applyTakeAway,
    required this.applyDelivery,
    required this.includeScInBase,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaxRule.fromJson(Map<String, dynamic> json) {
    // Helper function to parse rate dari berbagai tipe
    double parseRate(dynamic value) {
      if (value == null) return 0.0;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      if (value is String) {
        return double.tryParse(value) ?? 0.0;
      }
      return 0.0;
    }

    // Helper function to parse int dari berbagai tipe
    int parseInt(dynamic value, int defaultValue) {
      if (value == null) return defaultValue;
      if (value is int) return value;
      if (value is bool) return value ? 1 : 0;
      if (value is String) {
        return int.tryParse(value) ?? defaultValue;
      }
      return defaultValue;
    }

    return TaxRule(
      id: json['id']?.toString() ?? '',
      storeId: json['store_id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      rate: parseRate(json['rate']),
      applyDineIn: parseInt(json['apply_dine_in'], 0),
      applyTakeAway: parseInt(json['apply_take_away'], 0),
      applyDelivery: parseInt(json['apply_delivery'], 0),
      includeScInBase: parseInt(json['include_sc_in_base'], 0),
      isActive: parseInt(json['is_active'], 1),
      createdAt: json['created_at']?.toString() ?? '',
      updatedAt: json['updated_at']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'store_id': storeId,
      'code': code,
      'name': name,
      'rate': rate,
      'apply_dine_in': applyDineIn,
      'apply_take_away': applyTakeAway,
      'apply_delivery': applyDelivery,
      'include_sc_in_base': includeScInBase,
      'is_active': isActive,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  TaxRule copyWith({
    String? id,
    String? storeId,
    String? code,
    String? name,
    double? rate,
    int? applyDineIn,
    int? applyTakeAway,
    int? applyDelivery,
    int? includeScInBase,
    int? isActive,
    String? createdAt,
    String? updatedAt,
  }) {
    return TaxRule(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      code: code ?? this.code,
      name: name ?? this.name,
      rate: rate ?? this.rate,
      applyDineIn: applyDineIn ?? this.applyDineIn,
      applyTakeAway: applyTakeAway ?? this.applyTakeAway,
      applyDelivery: applyDelivery ?? this.applyDelivery,
      includeScInBase: includeScInBase ?? this.includeScInBase,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isActiveStatus => isActive == 1;
  bool get isDineInApplied => applyDineIn == 1;
  bool get isTakeAwayApplied => applyTakeAway == 1;
  bool get isDeliveryApplied => applyDelivery == 1;
  bool get isScIncludedInBase => includeScInBase == 1;
}

class TaxRuleResponse {
  final bool success;
  final String message;
  final List<TaxRule> data;

  TaxRuleResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory TaxRuleResponse.fromJson(Map<String, dynamic> json) {
    return TaxRuleResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: (json['data'] as List<dynamic>?)
              ?.map((item) => TaxRule.fromJson(item as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class SingleTaxRuleResponse {
  final bool success;
  final String message;
  final TaxRule data;

  SingleTaxRuleResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory SingleTaxRuleResponse.fromJson(Map<String, dynamic> json) {
    return SingleTaxRuleResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: TaxRule.fromJson(json['data'] as Map<String, dynamic>),
    );
  }
}
