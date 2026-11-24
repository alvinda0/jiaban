import '../../../data/models/inventory/inventory_model.dart';
import '../../../data/models/inventory/inventory_response.dart';
import '../../../data/models/inventory/stock_opname_model.dart';

abstract class InventoryState {}

class InventoryInitial extends InventoryState {}

class InventoryLoading extends InventoryState {}

class InventoryLoaded extends InventoryState {
  final List<InventoryModel> inventories;
  final InventoryMetadata metadata;

  InventoryLoaded({
    required this.inventories,
    required this.metadata,
  });
}

class InventoryError extends InventoryState {
  final String message;

  InventoryError(this.message);
}

class StockOpnameLoading extends InventoryState {}

class StockOpnameLoaded extends InventoryState {
  final List<StockOpnameSummary> summaries;

  StockOpnameLoaded({required this.summaries});
}

class StockOpnameError extends InventoryState {
  final String message;

  StockOpnameError(this.message);
}

class StockOpnameExporting extends InventoryState {}

class StockOpnameExported extends InventoryState {
  final String data;

  StockOpnameExported({required this.data});
}

class StockOpnameExportError extends InventoryState {
  final String message;

  StockOpnameExportError(this.message);
}
