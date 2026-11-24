class TaxResponse {
  final bool success;
  final List<Tax> data;

  TaxResponse({required this.success, required this.data});

  factory TaxResponse.fromJson(Map<String, dynamic> json) {
    return TaxResponse(
      success: json['success'] ?? false,
      data: json['data'] != null
          ? (json['data'] as List).map((e) => Tax.fromJson(e)).toList()
          : [],
    );
  }
}

class Tax {
  final String id;
  final String name;
  final String type;
  final double percentage;
  final String description;
  final bool isActive;
  final int priority;

  Tax({
    required this.id,
    required this.name,
    required this.type,
    required this.percentage,
    required this.description,
    required this.isActive,
    required this.priority,
  });

  factory Tax.fromJson(Map<String, dynamic> json) {
    return Tax(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      type: json['type'] ?? '',
      percentage: (json['percentage'] ?? 0).toDouble(),
      description: json['description'] ?? '',
      isActive: json['is_active'] ?? false,
      priority: json['priority'] ?? 0,
    );
  }
}
