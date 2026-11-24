import 'stock_product_model.dart';

class StockProductResponse {
  final bool success;
  final String message;
  final int status;
  final List<StockProductModel> data;
  final StockProductMetadata metadata;

  StockProductResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.data,
    required this.metadata,
  });

  factory StockProductResponse.fromJson(Map<String, dynamic> json) {
    return StockProductResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      data: (json['data'] as List<dynamic>?)
              ?.map((item) => StockProductModel.fromJson(item))
              .toList() ??
          [],
      metadata: StockProductMetadata.fromJson(json['metadata'] ?? {}),
    );
  }
}

class StockProductMetadata {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  StockProductMetadata({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory StockProductMetadata.fromJson(Map<String, dynamic> json) {
    return StockProductMetadata(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 10,
      total: json['total'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
    );
  }
}
