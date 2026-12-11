import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../data/models/product/product_response.dart';
import 'stock_product_event.dart';
import 'stock_product_state.dart';

class StockProductBloc extends Bloc<StockProductEvent, StockProductState> {
  final ProductRepository _repository;

  // Parameter load terakhir, dipakai untuk refresh di halaman yang sama
  int _lastPage = 1;
  int _lastLimit = 10;
  String? _lastSearch;
  String? _lastCategoryId;

  StockProductBloc(this._repository) : super(const StockProductInitial()) {
    on<LoadStockProducts>(_onLoadStockProducts);
    on<UpdateStockProduct>(_onUpdateStockProduct);
    on<AdjustStockQuantity>(_onAdjustStockQuantity);
    on<AdjustStockQuantityWithProduct>(_onAdjustStockQuantityWithProduct);
  }

  // ─────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────

  /// Ambil ulang data dengan page/limit/search/category terakhir
  /// tanpa emit Loading (tabel tidak berkedip jadi skeleton).
  Future<void> _refreshCurrentPage(Emitter<StockProductState> emit) async {
    debugPrint(
      '🔄 Refresh page $_lastPage (limit: $_lastLimit, search: $_lastSearch, category: $_lastCategoryId)',
    );

    var response = await _repository.getProducts(
      page: _lastPage,
      limit: _lastLimit,
      search: _lastSearch,
      categoryId: _lastCategoryId,
    );

    // Jika halaman ini jadi kosong (misal produk terakhir di halaman berubah
    // status), mundur ke halaman terakhir yang masih ada isinya.
    final totalPages = response.pagination?.totalPages ?? 1;
    if (response.data.isEmpty && _lastPage > 1 && _lastPage > totalPages) {
      _lastPage = totalPages < 1 ? 1 : totalPages;
      response = await _repository.getProducts(
        page: _lastPage,
        limit: _lastLimit,
        search: _lastSearch,
        categoryId: _lastCategoryId,
      );
    }

    emit(
      StockProductLoaded(
        products: response.data,
        pagination: response.pagination,
      ),
    );
  }

  Product? _findProductInState(String id) {
    final current = state;
    if (current is! StockProductLoaded) return null;
    for (final p in current.products) {
      if (p.id == id) return p;
    }
    return null;
  }

  // ─────────────────────────────────────────────
  // Load
  // ─────────────────────────────────────────────

  Future<void> _onLoadStockProducts(
    LoadStockProducts event,
    Emitter<StockProductState> emit,
  ) async {
    emit(const StockProductLoading());

    _lastPage = event.page;
    _lastLimit = event.limit ?? 10;
    _lastSearch = event.search;
    _lastCategoryId = event.categoryId;

    try {
      debugPrint(
        '📍 LoadStockProducts - page: $_lastPage, limit: $_lastLimit, search: $_lastSearch, category: $_lastCategoryId',
      );

      final response = await _repository.getProducts(
        page: _lastPage,
        limit: _lastLimit,
        search: _lastSearch,
        categoryId: _lastCategoryId,
      );

      debugPrint(
        '📍 Received ${response.data.length} items - page: ${response.pagination?.page}, total: ${response.pagination?.total}, totalPages: ${response.pagination?.totalPages}',
      );

      emit(
        StockProductLoaded(
          products: response.data,
          pagination: response.pagination,
        ),
      );
    } catch (e) {
      debugPrint('❌ LoadStockProducts error: $e');
      emit(StockProductError(e.toString()));
    }
  }

  // ─────────────────────────────────────────────
  // Update produk (field umum)
  // ─────────────────────────────────────────────

  Future<void> _onUpdateStockProduct(
    UpdateStockProduct event,
    Emitter<StockProductState> emit,
  ) async {
    // Optimistic update
    final current = state;
    if (current is StockProductLoaded) {
      emit(current.updateProduct(event.id, event.data));
    }

    try {
      await _repository.updateProduct(event.id, event.data, null);
      await _refreshCurrentPage(emit);
    } catch (e) {
      debugPrint('❌ UpdateStockProduct error: $e');
      emit(StockProductError(e.toString()));
    }
  }

  // ─────────────────────────────────────────────
  // Adjust qty (produk dicari dari state)
  // ─────────────────────────────────────────────

  Future<void> _onAdjustStockQuantity(
    AdjustStockQuantity event,
    Emitter<StockProductState> emit,
  ) async {
    final original = _findProductInState(event.id);

    if (original == null) {
      debugPrint('❌ AdjustStockQuantity: product ${event.id} not in state');
      emit(const StockProductError('Product not found'));
      return;
    }

    final newQty = original.stockQty + event.delta;

    debugPrint(
      '🔵 AdjustStockQuantity - ${original.name}: ${original.stockQty.toInt()} '
      '${event.delta >= 0 ? '+' : ''}${event.delta.toInt()} → ${newQty.toInt()}',
    );

    // Optimistic update
    final current = state;
    if (current is StockProductLoaded) {
      emit(current.updateProduct(event.id, {'stock_qty': newQty}));
    }

    try {
      await _repository.updateProductQuantity(
        productId: event.id,
        qty: newQty.toInt(),
      );
      await _refreshCurrentPage(emit);
    } catch (e) {
      debugPrint('❌ AdjustStockQuantity error: $e');
      emit(StockProductError(e.toString()));
    }
  }

  // ─────────────────────────────────────────────
  // Adjust qty (produk dikirim dari UI)
  // ─────────────────────────────────────────────

  Future<void> _onAdjustStockQuantityWithProduct(
    AdjustStockQuantityWithProduct event,
    Emitter<StockProductState> emit,
  ) async {
    final original = event.product as Product?;

    if (original == null) {
      debugPrint('❌ AdjustStockQuantityWithProduct: product is null');
      emit(const StockProductError('Product not found'));
      return;
    }

    final newQty = original.stockQty + event.delta;

    debugPrint(
      '🟢 AdjustStockQuantityWithProduct - ${original.name}: ${original.stockQty.toInt()} '
      '${event.delta >= 0 ? '+' : ''}${event.delta.toInt()} → ${newQty.toInt()} '
      '(page $_lastPage)',
    );

    try {
      await _repository.updateProductQuantity(
        productId: event.id,
        qty: newQty.toInt(),
      );
      debugPrint('✅ Qty updated, refreshing same page...');
      await _refreshCurrentPage(emit);
    } catch (e) {
      debugPrint('❌ AdjustStockQuantityWithProduct error: $e');
      emit(StockProductError(e.toString()));
    }
  }
}
