abstract class StockProductEvent {}

class LoadStockProducts extends StockProductEvent {
  final int page;
  final int? limit;
  final String? search;
  final String? categoryId;

  LoadStockProducts({this.page = 1, this.limit, this.search, this.categoryId});
}

class UpdateStockProduct extends StockProductEvent {
  final String id;
  final Map<String, dynamic> data;

  UpdateStockProduct(this.id, this.data);
}

class AdjustStockQuantity extends StockProductEvent {
  final String id;
  final double delta;
  final String? notes;

  AdjustStockQuantity({required this.id, required this.delta, this.notes});
}

class AdjustStockQuantityWithProduct extends StockProductEvent {
  final String id;
  final dynamic product; // Product from UI
  final double delta;
  final double newMinStock;
  final String? notes;

  AdjustStockQuantityWithProduct({
    required this.id,
    required this.product,
    required this.delta,
    required this.newMinStock,
    this.notes,
  });
}
