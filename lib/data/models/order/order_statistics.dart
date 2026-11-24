class OrderStatistics {
  final int totalOrdersToday;
  final int activeOrders;
  final int revenueToday;

  OrderStatistics({
    required this.totalOrdersToday,
    required this.activeOrders,
    required this.revenueToday,
  });

  factory OrderStatistics.fromJson(Map<String, dynamic> json) {
    return OrderStatistics(
      totalOrdersToday: json['total_orders_today'] ?? 0,
      activeOrders: json['active_orders'] ?? 0,
      revenueToday: json['revenue_today'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'total_orders_today': totalOrdersToday,
      'active_orders': activeOrders,
      'revenue_today': revenueToday,
    };
  }
}
