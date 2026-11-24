class StockProductModel {
  final String id;
  final String storeId;
  final String name;
  final String sku;
  final String unit;
  final int quantity;
  final int hpp;
  final int minimumStock;
  final int maxStock;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  StockProductModel({
    required this.id,
    required this.storeId,
    required this.name,
    required this.sku,
    required this.unit,
    required this.quantity,
    required this.hpp,
    required this.minimumStock,
    required this.maxStock,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  factory StockProductModel.fromJson(Map<String, dynamic> json) {
    return StockProductModel(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      name: json['name'] ?? '',
      sku: json['sku'] ?? '',
      unit: json['unit'] ?? '',
      quantity: json['quantity'] ?? 0,
      hpp: json['hpp'] ?? 0,
      minimumStock: json['minimum_stock'] ?? 0,
      maxStock: json['max_stock'] ?? 0,
      notes: json['notes'] ?? '',
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: DateTime.parse(json['updated_at']),
    );
  }
}
