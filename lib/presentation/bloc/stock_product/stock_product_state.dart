import '../../../data/models/stock/stock_product_model.dart';
import '../../../data/models/stock/stock_product_response.dart';

abstract class StockProductState {}

class StockProductInitial extends StockProductState {}

class StockProductLoading extends StockProductState {}

class StockProductLoaded extends StockProductState {
  final List<StockProductModel> products;
  final StockProductMetadata metadata;

  StockProductLoaded({
    required this.products,
    required this.metadata,
  });
}

class StockProductError extends StockProductState {
  final String message;

  StockProductError(this.message);
}
