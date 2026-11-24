abstract class StockProductEvent {}

class LoadStockProducts extends StockProductEvent {
  final int page;
  final int limit;
  final String? search;

  LoadStockProducts({
    this.page = 1,
    this.limit = 10,
    this.search,
  });
}

class CreateStockProduct extends StockProductEvent {
  final Map<String, dynamic> data;

  CreateStockProduct(this.data);
}

class UpdateStockProduct extends StockProductEvent {
  final String id;
  final Map<String, dynamic> data;

  UpdateStockProduct(this.id, this.data);
}

class DeleteStockProduct extends StockProductEvent {
  final String id;

  DeleteStockProduct(this.id);
}

class AdjustStockQuantity extends StockProductEvent {
  final String id;
  final double delta;
  final String? notes;

  AdjustStockQuantity({
    required this.id,
    required this.delta,
    this.notes,
  });
}
