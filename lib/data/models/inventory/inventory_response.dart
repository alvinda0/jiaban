import 'inventory_model.dart';

class InventoryMetadata {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  InventoryMetadata({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory InventoryMetadata.fromJson(Map<String, dynamic> json) {
    return InventoryMetadata(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 10,
      total: json['total'] ?? 0,
      totalPages: json['total_pages'] ?? 1,
    );
  }
}

class InventoryResponse {
  final bool success;
  final String message;
  final int status;
  final List<InventoryModel> data;
  final InventoryMetadata metadata;

  InventoryResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.data,
    required this.metadata,
  });

  factory InventoryResponse.fromJson(Map<String, dynamic> json) {
    return InventoryResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      data: (json['data'] as List<dynamic>?)
              ?.map((item) => InventoryModel.fromJson(item))
              .toList() ??
          [],
      metadata: InventoryMetadata.fromJson(json['metadata'] ?? {}),
    );
  }
}

class SingleInventoryResponse {
  final bool success;
  final String message;
  final int status;
  final String timestamp;
  final InventoryModel data;

  SingleInventoryResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.timestamp,
    required this.data,
  });

  factory SingleInventoryResponse.fromJson(Map<String, dynamic> json) {
    return SingleInventoryResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      timestamp: json['timestamp'] ?? '',
      data: InventoryModel.fromJson(json['data'] ?? {}),
    );
  }
}
