import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../data/models/product/product_response.dart';
import 'stock_product_event.dart';
import 'stock_product_state.dart';

class StockProductBloc extends Bloc<StockProductEvent, StockProductState> {
  final ProductRepository _repository;

  StockProductBloc(this._repository) : super(const StockProductInitial()) {
    on<LoadStockProducts>(_onLoadStockProducts);
    on<UpdateStockProduct>(_onUpdateStockProduct);
    on<AdjustStockQuantity>(_onAdjustStockQuantity);
  }

  Future<void> _onLoadStockProducts(
    LoadStockProducts event,
    Emitter<StockProductState> emit,
  ) async {
    emit(const StockProductLoading());
    try {
      debugPrint(
        '📍 BLoC LoadStockProducts - limit: ${event.limit}, search: ${event.search}, category: ${event.categoryId}',
      );
      final response = await _repository.getProducts(
        limit: event.limit,
        search: event.search,
        categoryId: event.categoryId,
      );
      debugPrint('📍 BLoC Response received - ${response.data.length} items');
      emit(StockProductLoaded(products: response.data));
    } catch (e) {
      debugPrint('📍 BLoC Error: $e');
      emit(StockProductError(e.toString()));
    }
  }

  Future<void> _onUpdateStockProduct(
    UpdateStockProduct event,
    Emitter<StockProductState> emit,
  ) async {
    // Apply optimistic update first
    if (state is StockProductLoaded) {
      final currentState = state as StockProductLoaded;
      emit(currentState.updateProduct(event.id, event.data));
    }

    try {
      await _repository.updateProduct(event.id, event.data, null);
      // Refresh data from server to confirm
      add(LoadStockProducts(limit: 10));
    } catch (e) {
      // On error, reload to get correct state from server
      add(LoadStockProducts(limit: 10));
      emit(StockProductError(e.toString()));
    }
  }

  Future<void> _onAdjustStockQuantity(
    AdjustStockQuantity event,
    Emitter<StockProductState> emit,
  ) async {
    // Apply optimistic update first
    if (state is StockProductLoaded) {
      final currentState = state as StockProductLoaded;
      final product = currentState.products.firstWhere(
        (p) => p.id == event.id,
        orElse: () => null as dynamic,
      );

      if (product != null) {
        final newQty = (product.stockQty) + event.delta;
        emit(currentState.updateProduct(event.id, {'stock_qty': newQty}));
      }
    }

    try {
      // Prepare update data
      final currentState = state as StockProductLoaded;
      final product = currentState.products.firstWhere(
        (p) => p.id == event.id,
        orElse: () => null as dynamic,
      );

      if (product != null) {
        final newQty = (product.stockQty) + event.delta;
        final updateData = {
          'name': product.name,
          'description': product.description ?? '',
          'price': product.price,
          'is_available': product.isAvailable,
          'track_stock': true,
          'stock_qty': newQty,
          'min_stock': product.minStock,
        };

        await _repository.updateProduct(event.id, updateData, null);
      }

      // Refresh data from server
      add(LoadStockProducts(limit: 10));
    } catch (e) {
      // On error, reload to get correct state
      add(LoadStockProducts(limit: 10));
      emit(StockProductError(e.toString()));
    }
  }
}
