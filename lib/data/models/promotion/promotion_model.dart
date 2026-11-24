class PromotionModel {
  final String id;
  final String name;
  final String description;
  final String discountType;
  final double discountValue;
  final double maxDiscount;
  final String timeType;
  final DateTime startDate;
  final DateTime endDate;
  final String days;
  final DateTime startTime;
  final DateTime endTime;
  final String promoCode;
  final int usageLimit;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  PromotionModel({
    required this.id,
    required this.name,
    required this.description,
    required this.discountType,
    required this.discountValue,
    required this.maxDiscount,
    required this.timeType,
    required this.startDate,
    required this.endDate,
    required this.days,
    required this.startTime,
    required this.endTime,
    required this.promoCode,
    required this.usageLimit,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PromotionModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDateTime(dynamic value) {
      if (value == null) return DateTime.now();
      try {
        return DateTime.parse(value.toString());
      } catch (e) {
        return DateTime.now();
      }
    }

    double parseDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      try {
        return double.parse(value.toString());
      } catch (e) {
        return 0.0;
      }
    }

    int parseInt(dynamic value) {
      if (value == null) return 0;
      if (value is int) return value;
      try {
        return int.parse(value.toString());
      } catch (e) {
        return 0;
      }
    }

    return PromotionModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      discountType: json['discount_type']?.toString() ?? '',
      discountValue: parseDouble(json['discount_value']),
      maxDiscount: parseDouble(json['max_discount']),
      timeType: json['time_type']?.toString() ?? '',
      startDate: parseDateTime(json['start_date']),
      endDate: parseDateTime(json['end_date']),
      days: json['days']?.toString() ?? '',
      startTime: parseDateTime(json['start_time']),
      endTime: parseDateTime(json['end_time']),
      promoCode: json['promo_code']?.toString() ?? '',
      usageLimit: parseInt(json['usage_limit']),
      status: json['status']?.toString() ?? '',
      createdAt: parseDateTime(json['created_at']),
      updatedAt: parseDateTime(json['updated_at']),
    );
  }
}

class PromotionMetadata {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  PromotionMetadata({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory PromotionMetadata.fromJson(Map<String, dynamic> json) {
    return PromotionMetadata(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 10,
      total: json['total'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
    );
  }
}
