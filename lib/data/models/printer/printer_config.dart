class PrinterConfig {
  final String id;
  final String name;
  final String ip;
  final String port;
  final String paperWidth;
  final String type; // 'cashier' atau 'kitchen'
  final String? categoryId; // Untuk printer kitchen
  final String? categoryName; // Untuk printer kitchen
  final bool isEnabled;

  PrinterConfig({
    required this.id,
    required this.name,
    required this.ip,
    required this.port,
    required this.paperWidth,
    required this.type,
    this.categoryId,
    this.categoryName,
    this.isEnabled = true,
  });

  // Convert to JSON untuk storage
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'ip': ip,
      'port': port,
      'paperWidth': paperWidth,
      'type': type,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'isEnabled': isEnabled,
    };
  }

  // Create from JSON
  factory PrinterConfig.fromJson(Map<String, dynamic> json) {
    return PrinterConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      ip: json['ip'] as String,
      port: json['port'] as String,
      paperWidth: json['paperWidth'] as String,
      type: json['type'] as String,
      categoryId: json['categoryId'] as String?,
      categoryName: json['categoryName'] as String?,
      isEnabled: json['isEnabled'] as bool? ?? true,
    );
  }

  // Copy with
  PrinterConfig copyWith({
    String? id,
    String? name,
    String? ip,
    String? port,
    String? paperWidth,
    String? type,
    String? categoryId,
    String? categoryName,
    bool? isEnabled,
  }) {
    return PrinterConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      ip: ip ?? this.ip,
      port: port ?? this.port,
      paperWidth: paperWidth ?? this.paperWidth,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  bool get isCashier => type == 'cashier';
  bool get isKitchen => type == 'kitchen';
}
