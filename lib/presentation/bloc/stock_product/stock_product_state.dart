import 'package:equatable/equatable.dart';

import '../../../data/models/product/product_response.dart';

abstract class StockProductState extends Equatable {
  const StockProductState();

  @override
  List<Object?> get props => [];
}

class StockProductInitial extends StockProductState {
  const StockProductInitial();
}

class StockProductLoading extends StockProductState {
  const StockProductLoading();
}

class StockProductLoaded extends StockProductState {
  final List<Product> products;
  final PaginationMetadata? pagination;
  final DateTime timestamp; // Force rebuild

  StockProductLoaded({required this.products, this.pagination})
    : timestamp = DateTime.now();

  // Create updated state with optimistically updated product
  StockProductLoaded updateProduct(
    String productId,
    Map<String, dynamic> data,
  ) {
    final updatedProducts = products.map((p) {
      if (p.id == productId) {
        return Product(
          id: p.id,
          storeId: p.storeId,
          categoryId: p.categoryId,
          sku: p.sku,
          name: p.name,
          description: p.description,
          imageUrl: p.imageUrl,
          price: p.price,
          costPrice: p.costPrice,
          trackStock: data['track_stock'] ?? p.trackStock,
          stockQty: data['stock_qty'] ?? p.stockQty,
          minStock: data['min_stock'] ?? p.minStock,
          isAvailable: p.isAvailable,
          isActive: p.isActive,
          sortOrder: p.sortOrder,
          createdAt: p.createdAt,
          updatedAt: p.updatedAt,
          categoryName: p.categoryName,
          variants: p.variants,
        );
      }
      return p;
    }).toList();

    return StockProductLoaded(
      products: updatedProducts,
      pagination: pagination,
    );
  }

  @override
  List<Object?> get props => [products, pagination, timestamp];
}

class StockProductError extends StockProductState {
  final String message;

  const StockProductError(this.message);

  @override
  List<Object?> get props => [message];
}
