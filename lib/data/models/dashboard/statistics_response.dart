class StatisticsResponse {
  final bool success;
  final String message;
  final int status;
  final StatisticsData data;

  StatisticsResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.data,
  });

  factory StatisticsResponse.fromJson(Map<String, dynamic> json) {
    return StatisticsResponse(
      success: json['success'],
      message: json['message'],
      status: json['status'],
      data: StatisticsData.fromJson(json['data']),
    );
  }
}

class StatisticsData {
  final String storeId;
  final int categoryCount;
  final int productCount;
  final DailyStats dailyStats;
  final WeeklyStats weeklyStats;
  final List<TrendingItem>? trendingItems;
  final ComplimentarySummary? complimentarySummary;

  StatisticsData({
    required this.storeId,
    required this.categoryCount,
    required this.productCount,
    required this.dailyStats,
    required this.weeklyStats,
    this.trendingItems,
    this.complimentarySummary,
  });

  factory StatisticsData.fromJson(Map<String, dynamic> json) {
    return StatisticsData(
      storeId: json['store_id'] ?? '',
      categoryCount: json['category_count'] ?? 0,
      productCount: json['product_count'] ?? 0,
      dailyStats: DailyStats.fromJson(json['daily_stats'] ?? {}),
      weeklyStats: WeeklyStats.fromJson(json['weekly_stats'] ?? {}),
      trendingItems: json['trending_items'] != null 
          ? (json['trending_items'] as List).map((e) => TrendingItem.fromJson(e)).toList()
          : null,
      complimentarySummary: json['complimentary_summary'] != null 
          ? ComplimentarySummary.fromJson(json['complimentary_summary'])
          : null,
    );
  }
}

class TrendingItem {
  final String id;
  final String name;
  final int orderCount;
  final double revenue;
  final String? imageUrl;
  final String? categoryName;

  TrendingItem({
    required this.id,
    required this.name,
    required this.orderCount,
    required this.revenue,
    this.imageUrl,
    this.categoryName,
  });

  factory TrendingItem.fromJson(Map<String, dynamic> json) {
    return TrendingItem(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      orderCount: json['order_count'] ?? 0,
      revenue: (json['total_revenue'] ?? 0).toDouble(),
      imageUrl: json['image_url'],
      categoryName: json['category_name'],
    );
  }
}

class DailyStats {
  final double totalEarnings;
  final int totalOrders;
  final String date;

  DailyStats({
    required this.totalEarnings,
    required this.totalOrders,
    required this.date,
  });

  factory DailyStats.fromJson(Map<String, dynamic> json) {
    return DailyStats(
      totalEarnings: (json['total_earnings'] ?? 0).toDouble(),
      totalOrders: json['total_orders'] ?? 0,
      date: json['date'] ?? '',
    );
  }
}

class WeeklyStats {
  final double totalEarnings;
  final int totalOrders;
  final String startDate;
  final String endDate;
  final List<DailyBreakdown> dailyBreakdown;

  WeeklyStats({
    required this.totalEarnings,
    required this.totalOrders,
    required this.startDate,
    required this.endDate,
    required this.dailyBreakdown,
  });

  factory WeeklyStats.fromJson(Map<String, dynamic> json) {
    return WeeklyStats(
      totalEarnings: (json['total_earnings'] ?? 0).toDouble(),
      totalOrders: json['total_orders'] ?? 0,
      startDate: json['start_date'] ?? '',
      endDate: json['end_date'] ?? '',
      dailyBreakdown: json['daily_breakdown'] != null
          ? (json['daily_breakdown'] as List).map((e) => DailyBreakdown.fromJson(e)).toList()
          : [],
    );
  }
}

class DailyBreakdown {
  final double totalEarnings;
  final int totalOrders;
  final String date;

  DailyBreakdown({
    required this.totalEarnings,
    required this.totalOrders,
    required this.date,
  });

  factory DailyBreakdown.fromJson(Map<String, dynamic> json) {
    return DailyBreakdown(
      totalEarnings: (json['total_earnings'] ?? 0).toDouble(),
      totalOrders: json['total_orders'] ?? 0,
      date: json['date'] ?? '',
    );
  }
}

class ComplimentarySummary {
  final int totalCount;
  final double totalValue;
  final List<ComplimentaryItem>? complimentaryItems;

  ComplimentarySummary({
    required this.totalCount,
    required this.totalValue,
    this.complimentaryItems,
  });

  factory ComplimentarySummary.fromJson(Map<String, dynamic> json) {
    return ComplimentarySummary(
      totalCount: json['total_count'] ?? 0,
      totalValue: (json['total_value'] ?? 0).toDouble(),
      complimentaryItems: json['complimentary_items'] != null 
          ? (json['complimentary_items'] as List).map((e) => ComplimentaryItem.fromJson(e)).toList()
          : null,
    );
  }
}

class ComplimentaryItem {
  final String id;
  final String name;
  final int orderCount;
  final double revenue;
  final String? imageUrl;
  final String? categoryName;

  ComplimentaryItem({
    required this.id,
    required this.name,
    required this.orderCount,
    required this.revenue,
    this.imageUrl,
    this.categoryName,
  });

  factory ComplimentaryItem.fromJson(Map<String, dynamic> json) {
    return ComplimentaryItem(
      id: json['id'] ?? '',
      name: json['product_name'] ?? json['name'] ?? '',
      orderCount: json['quantity'] ?? json['order_count'] ?? 0,
      revenue: (json['value'] ?? json['total_revenue'] ?? 0).toDouble(),
      imageUrl: json['image_url'],
      categoryName: json['category_name'],
    );
  }
}
