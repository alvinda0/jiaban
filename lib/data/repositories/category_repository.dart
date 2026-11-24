import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/dio_client.dart';
import '../models/category/category_response.dart';

class CategoryRepository {
  final DioClient _dioClient;

  CategoryRepository(this._dioClient);

  // Get store_id from SharedPreferences
  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found. Please login again.');
    }
    return storeId;
  }

  // Get all categories (flat or tree)
  Future<CategoryResponse> getCategories({
    bool asTree = false,
  }) async {
    try {
      final storeId = await _getStoreId();
      
      final queryParams = {
        if (asTree) 'tree': 'true',
      };

      final response = await _dioClient.dio.get(
        '/stores/$storeId/categories',
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );

      return CategoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load categories');
    }
  }

  // Get parent categories only
  Future<CategoryResponse> getParentCategories() async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.get(
        '/stores/$storeId/categories/parents',
      );

      return CategoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load parent categories');
    }
  }

  // Get single category
  Future<SingleCategoryResponse> getCategory(String id) async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.get(
        '/stores/$storeId/categories/$id',
      );

      return SingleCategoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load category');
    }
  }

  // Get subcategories
  Future<CategoryResponse> getSubcategories(String parentId) async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.get(
        '/stores/$storeId/categories/$parentId/subcategories',
      );

      return CategoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load subcategories');
    }
  }

  // Create category
  Future<SingleCategoryResponse> createCategory({
    required String name,
    String? parentId,
    int? sortOrder,
    bool isActive = true,
  }) async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.post(
        '/stores/$storeId/categories',
        data: {
          'name': name,
          if (parentId != null) 'parent_id': parentId,
          if (sortOrder != null) 'sort_order': sortOrder,
          'is_active': isActive,
        },
      );

      return SingleCategoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to create category');
    }
  }

  // Update category
  Future<SingleCategoryResponse> updateCategory({
    required String id,
    String? name,
    String? parentId,
    int? sortOrder,
    bool? isActive,
  }) async {
    try {
      final storeId = await _getStoreId();

      final data = <String, dynamic>{};
      if (name != null) data['name'] = name;
      if (parentId != null) data['parent_id'] = parentId;
      if (sortOrder != null) data['sort_order'] = sortOrder;
      if (isActive != null) data['is_active'] = isActive;

      final response = await _dioClient.dio.put(
        '/stores/$storeId/categories/$id',
        data: data,
      );

      return SingleCategoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to update category');
    }
  }

  // Delete category
  Future<void> deleteCategory(String id) async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.delete(
        '/stores/$storeId/categories/$id',
      );

      if (response.statusCode != 200 || response.data['success'] != true) {
        throw Exception(
            response.data['message'] ?? 'Failed to delete category');
      }
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to delete category');
    }
  }
}
