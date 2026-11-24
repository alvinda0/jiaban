import 'package:equatable/equatable.dart';

class QrCodeModel extends Equatable {
  final String id;
  final String storeId;
  final String code;
  final String tableNumber;
  final String type;
  final String serviceType;
  final String menuUrl;
  final DateTime? expiresAt;
  final bool isActive;

  const QrCodeModel({
    required this.id,
    required this.storeId,
    required this.code,
    required this.tableNumber,
    required this.type,
    required this.serviceType,
    required this.menuUrl,
    this.expiresAt,
    this.isActive = true,
  });

  factory QrCodeModel.fromJson(Map<String, dynamic> json) {
    return QrCodeModel(
      id: json['id'] ?? '',
      storeId: json['store_id'] ?? '',
      code: json['qr_token'] ?? json['code'] ?? '',
      tableNumber: json['number'] ?? json['table_number'] ?? '',
      type: json['type'] ?? '',
      serviceType: json['service_type'] ?? 'dine_in',
      menuUrl: json['qr_url'] ?? json['menu_url'] ?? '',
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'])
          : null,
      isActive: json['is_active'] == 1 || json['is_active'] == true,
    );
  }

  String getTableUrl() {
    return '$menuUrl&table_number=$tableNumber';
  }

  @override
  List<Object?> get props => [id, storeId, code, tableNumber, type, serviceType, menuUrl, expiresAt, isActive];
}

class QrCodeResponse extends Equatable {
  final bool success;
  final String message;
  final List<QrCodeModel> qrcodes;

  const QrCodeResponse({
    required this.success,
    required this.message,
    required this.qrcodes,
  });

  factory QrCodeResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final tables = data?['tables'] as List?;
    
    return QrCodeResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      qrcodes: tables != null
          ? tables.map((qr) => QrCodeModel.fromJson(qr as Map<String, dynamic>)).toList()
          : [],
    );
  }

  @override
  List<Object?> get props => [success, message, qrcodes];
}

class QrCodeMetadata extends Equatable {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const QrCodeMetadata({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory QrCodeMetadata.fromJson(Map<String, dynamic> json) {
    return QrCodeMetadata(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 10,
      total: json['total'] ?? 0,
      totalPages: json['total_pages'] ?? 1,
    );
  }

  @override
  List<Object?> get props => [page, limit, total, totalPages];
}
