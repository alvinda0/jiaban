import 'stock_movement_model.dart';

class StockMovementResponse {
  final bool success;
  final String message;
  final int status;
  final List<StockMovementModel> data;
  final StockMovementMetadata metadata;

  StockMovementResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.data,
    required this.metadata,
  });

  factory StockMovementResponse.fromJson(Map<String, dynamic> json) {
    return StockMovementResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      data: (json['data'] as List<dynamic>?)
              ?.map((item) => StockMovementModel.fromJson(item))
              .toList() ??
          [],
      metadata: StockMovementMetadata.fromJson(json['metadata'] ?? {}),
    );
  }
}

class StockMovementMetadata {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  StockMovementMetadata({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory StockMovementMetadata.fromJson(Map<String, dynamic> json) {
    return StockMovementMetadata(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 10,
      total: json['total'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
    );
  }
}
