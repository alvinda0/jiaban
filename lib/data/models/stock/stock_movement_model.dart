class StockMovementModel {
  final String id;
  final String storeId;
  final String stockProductId;
  final String type;
  final int quantity;
  final String unit;
  final String? referenceType;
  final String notes;
  final DateTime createdAt;

  StockMovementModel({
    required this.id,
    required this.storeId,
    required this.stockProductId,
    required this.type,
    required this.quantity,
    required this.unit,
    this.referenceType,
    required this.notes,
    required this.createdAt,
  });

  factory StockMovementModel.fromJson(Map<String, dynamic> json) {
    return StockMovementModel(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      stockProductId: json['stock_product_id'] ?? '',
      type: json['type'] ?? '',
      quantity: json['quantity'] ?? 0,
      unit: json['unit'] ?? '',
      referenceType: json['reference_type'],
      notes: json['notes'] ?? '',
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}
