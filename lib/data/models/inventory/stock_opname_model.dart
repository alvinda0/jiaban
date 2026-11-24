class StockOpnameSummary {
  final String inventoryId;
  final String inventoryName;
  final String sku;
  final String unit;
  final num previousQuantity;
  final num countedQuantity;
  final num delta;
  final DateTime date;

  StockOpnameSummary({
    required this.inventoryId,
    required this.inventoryName,
    required this.sku,
    required this.unit,
    required this.previousQuantity,
    required this.countedQuantity,
    required this.delta,
    required this.date,
  });

  factory StockOpnameSummary.fromJson(Map<String, dynamic> json) {
    return StockOpnameSummary(
      inventoryId: json['inventory_id'] ?? '',
      inventoryName: json['inventory_name'] ?? '',
      sku: json['sku'] ?? '',
      unit: json['unit'] ?? '',
      previousQuantity: json['previous_quantity'] ?? 0,
      countedQuantity: json['counted_quantity'] ?? 0,
      delta: json['delta'] ?? 0,
      date: DateTime.parse(json['date']),
    );
  }
}

class StockOpnameResponse {
  final bool success;
  final String message;
  final int status;
  final DateTime timestamp;
  final List<StockOpnameSummary> data;

  StockOpnameResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.timestamp,
    required this.data,
  });

  factory StockOpnameResponse.fromJson(Map<String, dynamic> json) {
    return StockOpnameResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      timestamp: DateTime.parse(json['timestamp']),
      data: (json['data'] as List<dynamic>?)
              ?.map((item) => StockOpnameSummary.fromJson(item))
              .toList() ??
          [],
    );
  }
}
