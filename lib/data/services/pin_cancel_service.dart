import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/dio_client.dart';

class PinCancelService {
  final DioClient dioClient;

  PinCancelService(this.dioClient);

  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found');
    }
    return storeId;
  }

  /// Cancel full order dengan PIN
  Future<Map<String, dynamic>> cancelFullOrder({
    required String orderId,
    required String pin,
    String reason = '',
  }) async {
    try {
      final storeId = await _getStoreId();
      final response = await dioClient.dio.post(
        '/stores/$storeId/pin/orders/$orderId/cancel-full',
        data: {
          'pin': pin,
          'reason': reason,
        },
      );

      if (response.statusCode == 200) {
        return response.data['data'] ?? {};
      }
      throw Exception('Failed to cancel order');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Gagal membatalkan pesanan',
      );
    }
  }

  /// Cancel single item dengan PIN
  Future<Map<String, dynamic>> cancelOrderItem({
    required String orderId,
    required String itemId,
    required String pin,
    String reason = '',
  }) async {
    try {
      final storeId = await _getStoreId();
      final response = await dioClient.dio.post(
        '/stores/$storeId/pin/orders/$orderId/items/$itemId/cancel',
        data: {
          'pin': pin,
          'reason': reason,
        },
      );

      if (response.statusCode == 200) {
        return response.data['data'] ?? {};
      }
      throw Exception('Failed to cancel item');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Gagal membatalkan item',
      );
    }
  }

  /// Reduce item quantity dengan PIN
  Future<Map<String, dynamic>> reduceItemQty({
    required String orderId,
    required String itemId,
    required int qtyToRemove,
    required String pin,
    String reason = '',
  }) async {
    try {
      final storeId = await _getStoreId();
      final response = await dioClient.dio.post(
        '/stores/$storeId/pin/orders/$orderId/items/$itemId/reduce-qty',
        data: {
          'pin': pin,
          'qtyToRemove': qtyToRemove,
          'reason': reason,
        },
      );

      if (response.statusCode == 200) {
        return response.data['data'] ?? {};
      }
      throw Exception('Failed to reduce quantity');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Gagal mengurangi jumlah',
      );
    }
  }
}
