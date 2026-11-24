import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_response.dart';
import '../../core/network/dio_client.dart';

class StoreRepository {
  final DioClient _dioClient;

  StoreRepository({required DioClient dioClient}) : _dioClient = dioClient;

  // Get store_id from SharedPreferences
  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found. Please login again.');
    }
    return storeId;
  }

  /// Get store details including logo URL
  Future<Store> getStoreDetails() async {
    try {
      final storeId = await _getStoreId();
      
      final response = await _dioClient.dio.get(
        '/stores/$storeId',
      );

      if (response.statusCode == 200) {
        final data = response.data;
        if (data is Map<String, dynamic>) {
          return Store.fromJson(data['data'] ?? data);
        }
      }

      throw Exception('Failed to get store details');
    } catch (e) {
      rethrow;
    }
  }

  /// Get store details by ID (public endpoint)
  Future<Store> getStoreDetailsById(String storeId) async {
    try {
      final response = await _dioClient.dio.get(
        '/stores/public/$storeId',
      );

      if (response.statusCode == 200) {
        final data = response.data;
        if (data is Map<String, dynamic>) {
          return Store.fromJson(data['data'] ?? data);
        }
      }

      throw Exception('Failed to get store details');
    } catch (e) {
      rethrow;
    }
  }
}
