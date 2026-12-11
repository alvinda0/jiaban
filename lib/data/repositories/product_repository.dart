import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product/product_response.dart';
import '../../core/network/dio_client.dart';

class ProductRepository {
  final DioClient _dioClient;

  ProductRepository(this._dioClient);

  // Get store_id from SharedPreferences
  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found. Please login again.');
    }
    return storeId;
  }

  Future<ProductResponse> getProducts({
    int page = 1,
    int? limit,
    String? search,
    String? categoryId,
  }) async {
    try {
      final storeId = await _getStoreId();

      final queryParams = <String, dynamic>{'store_id': storeId, 'page': page};
      if (limit != null) {
        queryParams['limit'] = limit;
      }
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }
      if (categoryId != null && categoryId.isNotEmpty) {
        queryParams['category_id'] = categoryId;
      }

      debugPrint('');
      debugPrint('═══════════════════════════════════════');
      debugPrint('📡 API CALL: GET /products');
      debugPrint('───────────────────────────────────────');
      debugPrint('🔗 URL: /products');
      debugPrint('📦 Query Params: $queryParams');
      debugPrint('───────────────────────────────────────');

      final response = await _dioClient.dio.get(
        '/products',
        queryParameters: queryParams,
      );

      debugPrint('✅ Response Status: ${response.statusCode}');
      debugPrint('📄 Response Body:');
      debugPrint(response.data.toString());
      debugPrint('═══════════════════════════════════════');
      debugPrint('');

      if (response.statusCode == 200) {
        return ProductResponse.fromJson(response.data);
      } else {
        throw Exception('Failed to get products: ${response.statusCode}');
      }
    } on DioException catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════');
      debugPrint('❌ API ERROR: GET /products');
      debugPrint('───────────────────────────────────────');
      debugPrint('❌ Status Code: ${e.response?.statusCode}');
      debugPrint('📄 Error Response:');
      debugPrint(e.response?.data.toString() ?? '(no response data)');
      debugPrint('═══════════════════════════════════════');
      debugPrint('');
      throw Exception(e.response?.data['message'] ?? 'Failed to get products');
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════');
      debugPrint('❌ UNKNOWN ERROR: GET /products');
      debugPrint('───────────────────────────────────────');
      debugPrint('Error Type: ${e.runtimeType}');
      debugPrint('Error: $e');
      debugPrint('═══════════════════════════════════════');
      debugPrint('');
      throw Exception('Failed to get products: $e');
    }
  }

  Future<void> createProduct(
    Map<String, dynamic> productData,
    String? imagePath,
  ) async {
    final storeId = await _getStoreId();

    try {
      // If there's an image, upload it first separately
      String? imageUrl;
      if (imagePath != null) {
        debugPrint('📷 Uploading image first: $imagePath');
        imageUrl = await _uploadProductImage(
          storeId,
          await MultipartFile.fromFile(imagePath),
        );
        debugPrint('✅ Image uploaded: $imageUrl');
      }

      // Prepare create data as JSON
      final createData = {
        'name': productData['name'],
        'description': productData['description'],
        'price': productData['price'] ?? productData['base_price'],
        'cost_price': productData['cost_price'] ?? productData['hpp'],
        'category_id': productData['category_id'],
        'is_available': productData['is_available'],
        'track_stock': productData['track_stock'] ?? false,
        if (productData['stock_qty'] != null)
          'stock_qty': productData['stock_qty'],
        if (productData['min_stock'] != null)
          'min_stock': productData['min_stock'],
        if (imageUrl != null) 'image_url': imageUrl,
      };

      debugPrint('📤 Creating product with data: ${jsonEncode(createData)}');
      debugPrint('📤 POST /stores/$storeId/products');

      final response = await _dioClient.dio.post(
        '/stores/$storeId/products',
        data: createData,
        options: Options(contentType: 'application/json'),
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(response.data['message'] ?? 'Failed to create product');
      }

      debugPrint('✅ ${response.statusCode} /stores/$storeId/products');
      debugPrint('✅ Product created successfully');
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/$storeId/products');
      debugPrint('❌ Error creating product: ${e.response?.data}');
      throw Exception(
        e.response?.data['message'] ?? 'Failed to create product',
      );
    }
  }

  Future<void> updateProduct(
    String id,
    Map<String, dynamic> productData,
    String? imagePath,
  ) async {
    final storeId = await _getStoreId();

    try {
      // If there's an image, upload it first separately
      String? imageUrl;
      if (imagePath != null) {
        debugPrint('📷 Uploading image first: $imagePath');
        imageUrl = await _uploadProductImage(
          storeId,
          await MultipartFile.fromFile(imagePath),
        );
        debugPrint('✅ Image uploaded: $imageUrl');
      }

      // Prepare update data as JSON - only include fields that are provided
      final updateData = <String, dynamic>{
        'name': productData['name'],
        'description': productData['description'],
        'price': productData['price'] ?? productData['base_price'],
        'is_available': productData['is_available'],
      };

      // Add optional fields only if they exist in productData
      if (productData.containsKey('cost_price') ||
          productData.containsKey('hpp')) {
        updateData['cost_price'] =
            productData['cost_price'] ?? productData['hpp'];
      }

      if (productData.containsKey('category_id')) {
        updateData['category_id'] = productData['category_id'];
      }

      if (productData.containsKey('track_stock')) {
        updateData['track_stock'] = productData['track_stock'];
      }

      if (productData.containsKey('stock_qty')) {
        updateData['stock_qty'] = productData['stock_qty'];
      }

      if (productData.containsKey('min_stock')) {
        updateData['min_stock'] = productData['min_stock'];
      }

      if (imageUrl != null) {
        updateData['image_url'] = imageUrl;
      }

      debugPrint(
        '📤 Updating product $id with data: ${jsonEncode(updateData)}',
      );
      debugPrint('📤 PUT /stores/$storeId/products/$id');

      final response = await _dioClient.dio.put(
        '/stores/$storeId/products/$id',
        data: updateData,
        options: Options(contentType: 'application/json'),
      );

      if (response.statusCode != 200) {
        throw Exception(response.data['message'] ?? 'Failed to update product');
      }

      debugPrint('✅ ${response.statusCode} /stores/$storeId/products/$id');
      debugPrint('✅ Product updated successfully');
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/$storeId/products/$id');
      debugPrint('❌ Error updating product: ${e.response?.data}');
      throw Exception(
        e.response?.data['message'] ?? 'Failed to update product',
      );
    }
  }

  // Helper method to upload product image
  Future<String> _uploadProductImage(
    String storeId,
    MultipartFile imageFile,
  ) async {
    try {
      final formData = FormData.fromMap({'image': imageFile});

      final response = await _dioClient.dio.post(
        '/stores/$storeId/products/upload-image',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        return response.data['data']['imageUrl'];
      } else {
        throw Exception('Failed to upload image');
      }
    } on DioException catch (e) {
      debugPrint('❌ Error uploading image: ${e.response?.data}');
      throw Exception(e.response?.data['message'] ?? 'Failed to upload image');
    }
  }

  Future<void> deleteProduct(String id) async {
    try {
      final storeId = await _getStoreId();

      debugPrint('🗑️ Deleting product $id');

      final response = await _dioClient.dio.delete(
        '/stores/$storeId/products/$id',
      );

      if (response.statusCode != 200 && response.statusCode != 204) {
        throw Exception(response.data['message'] ?? 'Failed to delete product');
      }

      debugPrint('✅ Product deleted successfully');
    } on DioException catch (e) {
      debugPrint('❌ Error deleting product: ${e.response?.data}');
      throw Exception(
        e.response?.data['message'] ?? 'Failed to delete product',
      );
    }
  }

  /// Update product quantity using dedicated endpoint
  Future<void> updateProductQuantity({
    required String productId,
    required int qty,
  }) async {
    final storeId = await _getStoreId();

    try {
      final payload = {'qty': qty};

      debugPrint('');
      debugPrint('═══════════════════════════════════════');
      debugPrint('📡 API CALL: PATCH /stores/$storeId/products/$productId/qty');
      debugPrint('───────────────────────────────────────');
      debugPrint('📦 Payload: ${jsonEncode(payload)}');
      debugPrint('───────────────────────────────────────');

      final response = await _dioClient.dio.patch(
        '/stores/$storeId/products/$productId/qty',
        data: payload,
        options: Options(contentType: 'application/json'),
      );

      debugPrint('✅ Response Status: ${response.statusCode}');
      debugPrint('📄 Response:');
      debugPrint('   - Success: ${response.data['success']}');
      debugPrint('   - Message: ${response.data['message']}');
      debugPrint('   - New Qty: ${response.data['data']['stock_qty']}');
      debugPrint('═══════════════════════════════════════');
      debugPrint('');

      if (response.statusCode != 200) {
        throw Exception(
          response.data['message'] ?? 'Failed to update product quantity',
        );
      }
    } on DioException catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════');
      debugPrint('❌ API ERROR: PATCH /stores/$storeId/products/$productId/qty');
      debugPrint('───────────────────────────────────────');
      debugPrint('❌ Status Code: ${e.response?.statusCode}');
      debugPrint('📄 Error Response:');
      debugPrint(e.response?.data.toString() ?? '(no response data)');
      debugPrint('═══════════════════════════════════════');
      debugPrint('');
      throw Exception(
        e.response?.data['message'] ?? 'Failed to update product quantity',
      );
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════');
      debugPrint('❌ UNKNOWN ERROR: update product quantity');
      debugPrint('───────────────────────────────────────');
      debugPrint('Error Type: ${e.runtimeType}');
      debugPrint('Error: $e');
      debugPrint('═══════════════════════════════════════');
      debugPrint('');
      throw Exception('Failed to update product quantity: $e');
    }
  }
}
