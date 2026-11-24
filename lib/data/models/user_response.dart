class UserResponse {
  final bool success;
  final String message;
  final UserData data;

  UserResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory UserResponse.fromJson(Map<String, dynamic> json) {
    return UserResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: UserData.fromJson(json['data'] ?? {}),
    );
  }
}

class UserData {
  final String id;
  final String name;
  final String email;
  final String? storeId;
  final String roleId;
  final String roleName;
  final bool isActive;
  final String? createdAt;

  UserData({
    required this.id,
    required this.name,
    required this.email,
    this.storeId,
    required this.roleId,
    required this.roleName,
    required this.isActive,
    this.createdAt,
  });

  factory UserData.fromJson(Map<String, dynamic> json) {
    return UserData(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      storeId: json['store_id'],
      roleId: json['role_id'] ?? '',
      roleName: json['role_name'] ?? '',
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'],
    );
  }

  // Helper getter for backward compatibility
  Store? get store => storeId != null ? Store(id: storeId!) : null;
  
  // Helper getter for role
  Role get role => Role(
    id: roleId,
    name: roleName,
    description: '',
    tenantType: '',
  );

  // Helper getter for user object (for backward compatibility)
  User get user => User(
    id: id,
    name: name,
    email: email,
    isStaff: false,
    createdAt: createdAt,
    lastLoginAt: null,
  );

  List<String> get permissions => [];
}

class User {
  final String id;
  final String name;
  final String email;
  final bool isStaff;
  final String? createdAt;
  final String? lastLoginAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.isStaff,
    this.createdAt,
    this.lastLoginAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      isStaff: json['is_staff'] ?? false,
      createdAt: json['created_at'],
      lastLoginAt: json['last_login_at'],
    );
  }
}

class Role {
  final String id;
  final String name;
  final String description;
  final String tenantType;

  Role({
    required this.id,
    required this.name,
    required this.description,
    required this.tenantType,
  });

  factory Role.fromJson(Map<String, dynamic> json) {
    return Role(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      tenantType: json['tenant_type'] ?? '',
    );
  }
}

class Store {
  final String id;
  final String? name;
  final String? address;
  final String? phone;
  final String? logoUrl;
  final bool? isActive;

  Store({
    required this.id,
    this.name,
    this.address,
    this.phone,
    this.logoUrl,
    this.isActive,
  });

  factory Store.fromJson(Map<String, dynamic> json) {
    return Store(
      id: json['id'] ?? '',
      name: json['name'],
      address: json['address'],
      phone: json['phone'],
      logoUrl: json['logo_url'],
      isActive: json['is_active'],
    );
  }
}
