class InventoryModel {
  final String id;
  final String storeId;
  final String name;
  final String sku;
  final num quantity;
  final String unit;
  final num price;
  final num minimumStock;
  final bool isAvailable;
  final String vendorName;
  final String vendorPaymentStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  InventoryModel({
    required this.id,
    required this.storeId,
    required this.name,
    required this.sku,
    required this.quantity,
    required this.unit,
    required this.price,
    required this.minimumStock,
    required this.isAvailable,
    required this.vendorName,
    required this.vendorPaymentStatus,
    required this.createdAt,
    required this.updatedAt,
  });

  factory InventoryModel.fromJson(Map<String, dynamic> json) {
    return InventoryModel(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      name: json['name'] ?? '',
      sku: json['sku'] ?? '',
      quantity: json['quantity'] ?? 0,
      unit: json['unit'] ?? '',
      price: json['price'] ?? 0,
      minimumStock: json['minimum_stock'] ?? 0,
      isAvailable: json['is_available'] ?? false,
      vendorName: json['vendor_name'] ?? '',
      vendorPaymentStatus: json['vendor_payment_status'] ?? '',
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: DateTime.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'store_id': storeId,
      'name': name,
      'sku': sku,
      'quantity': quantity,
      'unit': unit,
      'price': price,
      'minimum_stock': minimumStock,
      'is_available': isAvailable,
      'vendor_name': vendorName,
      'vendor_payment_status': vendorPaymentStatus,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
