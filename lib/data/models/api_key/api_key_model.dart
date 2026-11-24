class ApiKeyResponse {
  final bool success;
  final String message;
  final int status;
  final String timestamp;
  final List<ApiKey> data;

  ApiKeyResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.timestamp,
    required this.data,
  });

  factory ApiKeyResponse.fromJson(Map<String, dynamic> json) {
    return ApiKeyResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      timestamp: json['timestamp'] ?? '',
      data: json['data'] != null
          ? (json['data'] as List).map((e) => ApiKey.fromJson(e)).toList()
          : [],
    );
  }
}

class ApiKey {
  final String id;
  final String name;
  final String key;
  final String secret;
  final String callbackUrl;
  final bool isActive;
  final String description;
  final String createdAt;
  final String updatedAt;

  ApiKey({
    required this.id,
    required this.name,
    required this.key,
    required this.secret,
    required this.callbackUrl,
    required this.isActive,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ApiKey.fromJson(Map<String, dynamic> json) {
    return ApiKey(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      key: json['key'] ?? '',
      secret: json['secret'] ?? '',
      callbackUrl: json['callback_url'] ?? '',
      isActive: json['is_active'] ?? false,
      description: json['description'] ?? '',
      createdAt: json['created_at'] ?? '',
      updatedAt: json['updated_at'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'key': key,
      'secret': secret,
      'callback_url': callbackUrl,
      'is_active': isActive,
      'description': description,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
