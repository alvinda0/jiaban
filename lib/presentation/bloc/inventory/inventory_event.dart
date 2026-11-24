abstract class InventoryEvent {}

class LoadInventories extends InventoryEvent {
  final int page;
  final int limit;
  final String? search;
  final String? sort;

  LoadInventories({
    this.page = 1,
    this.limit = 10,
    this.search,
    this.sort,
  });
}

class CreateInventory extends InventoryEvent {
  final Map<String, dynamic> data;

  CreateInventory(this.data);
}

class UpdateInventory extends InventoryEvent {
  final String id;
  final String name;
  final num quantity;
  final String unit;
  final num minimumStock;

  UpdateInventory({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.minimumStock,
  });
}

class DeleteInventory extends InventoryEvent {
  final String id;

  DeleteInventory(this.id);
}

class LoadStockOpnameSummary extends InventoryEvent {
  final String? startDate;
  final String? endDate;

  LoadStockOpnameSummary({
    this.startDate,
    this.endDate,
  });
}

class CreateStockOpname extends InventoryEvent {
  final String inventoryId;
  final num quantity;
  final String unit;
  final String? notes;
  final String? date;

  CreateStockOpname({
    required this.inventoryId,
    required this.quantity,
    required this.unit,
    this.notes,
    this.date,
  });
}

class ExportStockOpname extends InventoryEvent {
  final String? startDate;
  final String? endDate;

  ExportStockOpname({
    this.startDate,
    this.endDate,
  });
}
