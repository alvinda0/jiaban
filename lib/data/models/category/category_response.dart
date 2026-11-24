import 'category_model.dart';

class CategoryResponse {
  final bool success;
  final String message;
  final List<CategoryModel> data;

  CategoryResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory CategoryResponse.fromJson(Map<String, dynamic> json) {
    return CategoryResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: (json['data'] as List<dynamic>?)
              ?.map((item) => CategoryModel.fromJson(item))
              .toList() ??
          [],
    );
  }
}

class SingleCategoryResponse {
  final bool success;
  final String message;
  final CategoryModel data;

  SingleCategoryResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory SingleCategoryResponse.fromJson(Map<String, dynamic> json) {
    return SingleCategoryResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: CategoryModel.fromJson(json['data'] ?? {}),
    );
  }
}
