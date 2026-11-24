import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/stock_product_repository.dart';
import 'stock_product_event.dart';
import 'stock_product_state.dart';

class StockProductBloc extends Bloc<StockProductEvent, StockProductState> {
  final StockProductRepository _repository;

  StockProductBloc(this._repository) : super(StockProductInitial()) {
    on<LoadStockProducts>(_onLoadStockProducts);
    on<CreateStockProduct>(_onCreateStockProduct);
    on<UpdateStockProduct>(_onUpdateStockProduct);
    on<DeleteStockProduct>(_onDeleteStockProduct);
    on<AdjustStockQuantity>(_onAdjustStockQuantity);
  }

  Future<void> _onLoadStockProducts(
    LoadStockProducts event,
    Emitter<StockProductState> emit,
  ) async {
    emit(StockProductLoading());
    try {
      final response = await _repository.getStockProducts(
        page: event.page,
        limit: event.limit,
        search: event.search,
      );
      emit(StockProductLoaded(
        products: response.data,
        metadata: response.metadata,
      ));
    } catch (e) {
      emit(StockProductError(e.toString()));
    }
  }

  Future<void> _onCreateStockProduct(
    CreateStockProduct event,
    Emitter<StockProductState> emit,
  ) async {
    try {
      await _repository.createStockProduct(event.data);
      add(LoadStockProducts());
    } catch (e) {
      emit(StockProductError(e.toString()));
    }
  }

  Future<void> _onUpdateStockProduct(
    UpdateStockProduct event,
    Emitter<StockProductState> emit,
  ) async {
    try {
      await _repository.updateStockProduct(event.id, event.data);
      add(LoadStockProducts());
    } catch (e) {
      emit(StockProductError(e.toString()));
    }
  }

  Future<void> _onDeleteStockProduct(
    DeleteStockProduct event,
    Emitter<StockProductState> emit,
  ) async {
    try {
      await _repository.deleteStockProduct(event.id);
      add(LoadStockProducts());
    } catch (e) {
      emit(StockProductError(e.toString()));
    }
  }

  Future<void> _onAdjustStockQuantity(
    AdjustStockQuantity event,
    Emitter<StockProductState> emit,
  ) async {
    try {
      await _repository.adjustQuantity(
        productId: event.id,
        delta: event.delta,
        notes: event.notes,
      );
      add(LoadStockProducts());
    } catch (e) {
      emit(StockProductError(e.toString()));
    }
  }
}
