import 'package:dio/dio.dart';
import '../../core/network/dio_client.dart';
import '../../core/constants/api_constants.dart';
import '../models/stock/stock_product_response.dart';
import '../models/stock/stock_movement_response.dart';

class StockProductRepository {
  final DioClient _dioClient;

  StockProductRepository(this._dioClient);

  Future<StockProductResponse> getStockProducts({
    int page = 1,
    int limit = 10,
    String? search,
  }) async {
    try {
      final queryParams = {
        'page': page,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search,
      };

      final response = await _dioClient.dio.get(
        ApiConstants.stockProducts,
        queryParameters: queryParams,
      );

      return StockProductResponse.fromJson(response.data);
    } catch (e) {
      throw Exception('Failed to load stock products: $e');
    }
  }

  Future<void> createStockProduct(Map<String, dynamic> data) async {
    try {
      final response = await _dioClient.dio.post(
        ApiConstants.stockProducts,
        data: data,
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(response.data['message'] ?? 'Failed to create stock product');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to create stock product');
    }
  }

  Future<void> updateStockProduct(String id, Map<String, dynamic> data) async {
    try {
      final response = await _dioClient.dio.put(
        '${ApiConstants.stockProducts}/$id',
        data: data,
      );

      if (response.statusCode != 200) {
        throw Exception(response.data['message'] ?? 'Failed to update stock product');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to update stock product');
    }
  }

  Future<void> deleteStockProduct(String id) async {
    try {
      final response = await _dioClient.dio.delete('${ApiConstants.stockProducts}/$id');

      if (response.statusCode != 200 || response.data['success'] != true) {
        throw Exception(response.data['message'] ?? 'Failed to delete stock product');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to delete stock product');
    }
  }

  Future<StockMovementResponse> getStockMovements({
    required String productId,
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final queryParams = {
        'page': page,
        'limit': limit,
      };

      final response = await _dioClient.dio.get(
        '${ApiConstants.stockProducts}/$productId/history',
        queryParameters: queryParams,
      );

      return StockMovementResponse.fromJson(response.data);
    } catch (e) {
      throw Exception('Failed to load stock movements: $e');
    }
  }

  Future<void> adjustQuantity({
    required String productId,
    required double delta,
    String? notes,
  }) async {
    try {
      final data = {
        'delta': delta,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      };

      final response = await _dioClient.dio.patch(
        '${ApiConstants.stockProducts}/$productId/quantity',
        data: data,
      );

      if (response.statusCode != 200) {
        throw Exception(response.data['message'] ?? 'Failed to adjust quantity');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to adjust quantity');
    }
  }
}
