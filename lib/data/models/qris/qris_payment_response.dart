class QrisPaymentResponse {
  final bool success;
  final String message;
  final int status;
  final String timestamp;
  final QrisPaymentData data;

  QrisPaymentResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.timestamp,
    required this.data,
  });

  factory QrisPaymentResponse.fromJson(Map<String, dynamic> json) {
    return QrisPaymentResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      timestamp: json['timestamp'] ?? '',
      data: QrisPaymentData.fromJson(json['data'] ?? {}),
    );
  }
}

class QrisPaymentData {
  final String transactionId;
  final String qrisData;
  final int amount;
  final String status;
  final String orderId;
  final String expiresAt;

  QrisPaymentData({
    required this.transactionId,
    required this.qrisData,
    required this.amount,
    required this.status,
    required this.orderId,
    required this.expiresAt,
  });

  factory QrisPaymentData.fromJson(Map<String, dynamic> json) {
    return QrisPaymentData(
      transactionId: json['transaction_id'] ?? '',
      qrisData: json['qris_data'] ?? '',
      amount: json['amount'] ?? 0,
      status: json['status'] ?? '',
      orderId: json['order_id'] ?? '',
      expiresAt: json['expires_at'] ?? '',
    );
  }
}

class QrisStatusResponse {
  final bool success;
  final String message;
  final int status;
  final String timestamp;
  final QrisStatusData data;

  QrisStatusResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.timestamp,
    required this.data,
  });

  factory QrisStatusResponse.fromJson(Map<String, dynamic> json) {
    return QrisStatusResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      timestamp: json['timestamp'] ?? '',
      data: QrisStatusData.fromJson(json['data'] ?? {}),
    );
  }
}

class QrisStatusData {
  final String orderId;
  final String transactionId;
  final String status;
  final String method;

  QrisStatusData({
    required this.orderId,
    required this.transactionId,
    required this.status,
    required this.method,
  });

  factory QrisStatusData.fromJson(Map<String, dynamic> json) {
    return QrisStatusData(
      orderId: json['order_id'] ?? '',
      transactionId: json['transaction_id'] ?? '',
      status: json['status'] ?? '',
      method: json['method'] ?? '',
    );
  }
}
