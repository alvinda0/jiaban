import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/inventory_repository.dart';
import 'inventory_event.dart';
import 'inventory_state.dart';

class InventoryBloc extends Bloc<InventoryEvent, InventoryState> {
  final InventoryRepository _repository;

  InventoryBloc(this._repository) : super(InventoryInitial()) {
    on<LoadInventories>(_onLoadInventories);
    on<CreateInventory>(_onCreateInventory);
    on<UpdateInventory>(_onUpdateInventory);
    on<DeleteInventory>(_onDeleteInventory);
    on<LoadStockOpnameSummary>(_onLoadStockOpnameSummary);
    on<CreateStockOpname>(_onCreateStockOpname);
    on<ExportStockOpname>(_onExportStockOpname);
  }

  Future<void> _onLoadInventories(
    LoadInventories event,
    Emitter<InventoryState> emit,
  ) async {
    emit(InventoryLoading());
    try {
      final response = await _repository.getInventories(
        page: event.page,
        limit: event.limit,
        search: event.search,
        sort: event.sort,
      );
      emit(InventoryLoaded(
        inventories: response.data,
        metadata: response.metadata,
      ));
    } catch (e) {
      emit(InventoryError(e.toString()));
    }
  }

  Future<void> _onCreateInventory(
    CreateInventory event,
    Emitter<InventoryState> emit,
  ) async {
    try {
      await _repository.createInventory(event.data);
      add(LoadInventories());
    } catch (e) {
      emit(InventoryError(e.toString()));
    }
  }

  Future<void> _onUpdateInventory(
    UpdateInventory event,
    Emitter<InventoryState> emit,
  ) async {
    try {
      await _repository.updateInventory(
        id: event.id,
        name: event.name,
        quantity: event.quantity,
        unit: event.unit,
        minimumStock: event.minimumStock,
      );
      add(LoadInventories());
    } catch (e) {
      emit(InventoryError(e.toString()));
    }
  }

  Future<void> _onDeleteInventory(
    DeleteInventory event,
    Emitter<InventoryState> emit,
  ) async {
    try {
      await _repository.deleteInventory(event.id);
      add(LoadInventories());
    } catch (e) {
      emit(InventoryError(e.toString()));
    }
  }

  Future<void> _onLoadStockOpnameSummary(
    LoadStockOpnameSummary event,
    Emitter<InventoryState> emit,
  ) async {
    emit(StockOpnameLoading());
    try {
      final response = await _repository.getStockOpnameSummary(
        startDate: event.startDate,
        endDate: event.endDate,
      );
      emit(StockOpnameLoaded(summaries: response.data));
    } catch (e) {
      emit(StockOpnameError(e.toString()));
    }
  }

  Future<void> _onCreateStockOpname(
    CreateStockOpname event,
    Emitter<InventoryState> emit,
  ) async {
    try {
      await _repository.createStockOpname(
        inventoryId: event.inventoryId,
        quantity: event.quantity,
        unit: event.unit,
        notes: event.notes,
        date: event.date,
      );
      // Reload stock opname summary after creation
      add(LoadStockOpnameSummary());
    } catch (e) {
      emit(StockOpnameError(e.toString()));
    }
  }

  Future<void> _onExportStockOpname(
    ExportStockOpname event,
    Emitter<InventoryState> emit,
  ) async {
    emit(StockOpnameExporting());
    try {
      final data = await _repository.exportStockOpname(
        startDate: event.startDate,
        endDate: event.endDate,
      );
      emit(StockOpnameExported(data: data));
    } catch (e) {
      emit(StockOpnameExportError(e.toString()));
    }
  }
}
