import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/order/order_response.dart';
import '../models/order/order_detail.dart';
import '../../core/network/dio_client.dart';

class OrderRepository {
  final DioClient _dioClient;

  OrderRepository(this._dioClient);

  Future<OrderResponse> getOrders({
    int page = 1,
    int limit = 10,
    String? search,
    String? method,
    String? statusPembayaran,
    String? status,
    String? orderType,
    String? sortBy,
    String? startDate,
    String? endDate,
  }) async {
    try {
      final storeId = await _getStoreId();

      final queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        if (search != null && search.isNotEmpty) 'search': search,
        if (method != null && method.isNotEmpty) 'method': method,
        if (statusPembayaran != null && statusPembayaran.isNotEmpty)
          'payment_status': statusPembayaran,
        if (status != null && status.isNotEmpty) 'status': status,
        if (orderType != null && orderType.isNotEmpty) 'order_type': orderType,
        if (sortBy != null && sortBy.isNotEmpty) 'sort_by': sortBy,
        if (startDate != null && startDate.isNotEmpty) 'date_from': startDate,
        if (endDate != null && endDate.isNotEmpty) 'date_to': endDate,
      };

      debugPrint('📤 GET /stores/$storeId/orders');
      debugPrint('📦 Query params: $queryParams');
      debugPrint('   start_date: $startDate');
      debugPrint('   end_date: $endDate');

      final response = await _dioClient.dio.get(
        '/stores/$storeId/orders',
        queryParameters: queryParams,
      );
      debugPrint('✅ ${response.statusCode} /stores/$storeId/orders');

      if (response.statusCode == 200)
        return OrderResponse.fromJson(response.data);
      throw Exception('Failed to get orders');
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/.../orders');
      throw Exception(e.response?.data['message'] ?? 'Failed to get orders');
    }
  }

  Future<Map<String, dynamic>> updateOrderStatus(
    String orderId,
    String newStatus, {
    String? notes,
  }) async {
    try {
      final storeId = await _getStoreId();

      // Send status directly without 'order' wrapper (confirmed working from web test)
      final data = <String, dynamic>{
        'status': newStatus,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      };

      debugPrint('📤 PUT /stores/$storeId/orders/$orderId');
      debugPrint('📦 Request body: $data');

      final response = await _dioClient.dio.put(
        '/stores/$storeId/orders/$orderId',
        data: data,
      );

      debugPrint('✅ ${response.statusCode} /stores/$storeId/orders/$orderId');
      debugPrint('📦 Response data: ${response.data}');

      if (response.statusCode == 200) {
        // Validate response structure
        if (response.data is Map && response.data['success'] == false) {
          final errorMessage =
              response.data['message'] ?? 'Failed to update order status';
          debugPrint('⚠️ Backend returned success=false: $errorMessage');
          throw Exception(errorMessage);
        }
        return response.data;
      }

      final errorMessage =
          response.data?['message'] ?? 'Failed to update order status';
      throw Exception(errorMessage);
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/.../orders/$orderId');
      final errorMessage =
          e.response?.data?['message'] ?? 'Failed to update order status';
      throw Exception(errorMessage);
    }
  }

  /// Accept order - change status to "processing"
  Future<Map<String, dynamic>> acceptOrder(String orderId) async {
    try {
      final storeId = await _getStoreId();

      debugPrint('📤 POST /stores/$storeId/orders/$orderId/accept');

      final response = await _dioClient.dio.post(
        '/stores/$storeId/orders/$orderId/accept',
      );

      debugPrint(
        '✅ ${response.statusCode} /stores/$storeId/orders/$orderId/accept',
      );
      debugPrint('📦 Response: ${response.data}');

      if (response.statusCode == 200) {
        return response.data;
      }

      final errorMessage =
          response.data?['message'] ?? 'Failed to accept order';
      throw Exception(errorMessage);
    } on DioException catch (e) {
      debugPrint(
        '❌ ${e.response?.statusCode} /stores/.../orders/$orderId/accept',
      );
      final errorMessage =
          e.response?.data?['message'] ?? 'Failed to accept order';
      throw Exception(errorMessage);
    }
  }

  // Get store_id from SharedPreferences
  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found. Please login again.');
    }
    return storeId;
  }

  Future<Map<String, dynamic>> createOrder(
    Map<String, dynamic> orderData,
  ) async {
    try {
      final storeId = await _getStoreId();

      // Extract data from old format
      final order = orderData['order'] as Map<String, dynamic>;
      final orderDetails = orderData['order_details'] as List<dynamic>;

      // Get table_id from table_number
      // table_id should be passed from the UI layer since it already has the QR code data
      final tableId = order['table_id'] as String?;
      if (tableId == null || tableId.isEmpty) {
        throw Exception('Table ID is required');
      }

      // Convert order_method (DINE_IN -> dine_in, TAKE_AWAY -> take_away)
      String orderType = (order['order_method'] as String).toLowerCase();

      // Prepare items array
      List<Map<String, dynamic>> items = orderDetails.map((item) {
        final itemMap = <String, dynamic>{
          'product_id': item['product_id'],
          'qty': item['quantity'],
        };

        // Add notes if provided
        if (item['note'] != null && (item['note'] as String).isNotEmpty) {
          itemMap['notes'] = item['note'];
        }

        // Add variants if provided
        if (item['variants'] != null && (item['variants'] as List).isNotEmpty) {
          itemMap['variants'] = item['variants'];
        }

        return itemMap;
      }).toList();

      // Build request body in new format
      final requestBody = <String, dynamic>{
        'table_id': tableId,
        'order_type': orderType,
        'customer_name': order['customer_name'],
        'customer_phone': order['customer_phone'],
        'items': items,
      };

      // Add voucher_code if provided
      if (order['promo_code'] != null &&
          (order['promo_code'] as String).isNotEmpty) {
        requestBody['voucher_code'] = order['promo_code'];
      }

      // Add notes if provided
      if (order['notes'] != null && (order['notes'] as String).isNotEmpty) {
        requestBody['notes'] = order['notes'];
      }

      debugPrint('📤 POST /stores/$storeId/orders');
      debugPrint('📦 Request body: $requestBody');

      final response = await _dioClient.dio.post(
        '/stores/$storeId/orders',
        data: requestBody,
      );

      debugPrint('✅ ${response.statusCode} /stores/$storeId/orders');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      // Handle non-success status codes (like 400) that still return a response
      final errorMessage =
          response.data?['message'] ?? 'Failed to create order';
      throw Exception(errorMessage);
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/.../orders');
      // Handle network errors and other DioExceptions
      final errorMessage =
          e.response?.data?['message'] ?? 'Failed to create order';
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> getOrderDetail(String orderId) async {
    try {
      final storeId = await _getStoreId();

      debugPrint('📤 GET /stores/$storeId/orders/$orderId/details');
      final response = await _dioClient.dio.get(
        '/stores/$storeId/orders/$orderId/details',
      );
      debugPrint(
        '✅ ${response.statusCode} /stores/$storeId/orders/$orderId/details',
      );

      if (response.statusCode == 200) {
        // New API response structure: { success, message, data: {...} }
        // Data already contains the order object directly
        return response.data;
      }
      throw Exception('Failed to get order detail');
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/.../orders/.../details');
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get order detail',
      );
    }
  }

  Future<OrderDetail> getOrderDetailObject(String orderId) async {
    try {
      final storeId = await _getStoreId();

      debugPrint('📤 GET /stores/$storeId/orders/$orderId/details');
      final response = await _dioClient.dio.get(
        '/stores/$storeId/orders/$orderId/details',
      );
      debugPrint(
        '✅ ${response.statusCode} /stores/$storeId/orders/$orderId/details',
      );

      if (response.statusCode == 200) {
        // New API response structure: { success, message, data: {...} }
        final responseData = response.data;
        if (responseData['data'] != null) {
          return OrderDetail.fromJson(responseData['data']);
        }
        throw Exception('Invalid response structure');
      }
      throw Exception('Failed to get order detail');
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/.../orders/.../details');
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get order detail',
      );
    }
  }

  Future<Map<String, dynamic>> updateOrder(
    String orderId,
    Map<String, dynamic> orderData,
  ) async {
    try {
      final response = await _dioClient.dio.put(
        '/v2/orders/$orderId',
        data: orderData,
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to update order');
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to update order');
    }
  }

  Future<Map<String, dynamic>> addItemsToOrder(
    String orderId,
    List<Map<String, dynamic>> addItems,
  ) async {
    try {
      final storeId = await _getStoreId();

      // Transform addItems format to new API format
      // Old format: [{product_id, quantity, note, variants}]
      // New format: POST /stores/{store_id}/orders/{order_id}/items with {product_id, qty, notes, variants}

      debugPrint('📤 POST /stores/$storeId/orders/$orderId/items');
      debugPrint('📦 Adding ${addItems.length} items');

      // Build batch request body with new format
      final requestBody = <String, dynamic>{
        'store_id': storeId,
        'items': addItems.map((item) {
          final itemData = <String, dynamic>{
            'product_id': item['product_id'],
            'qty': item['qty'] ?? item['quantity'] ?? 1,
          };

          // Add notes if provided
          if (item['notes'] != null && (item['notes'] as String).isNotEmpty) {
            itemData['notes'] = item['notes'];
          } else if (item['note'] != null &&
              (item['note'] as String).isNotEmpty) {
            itemData['notes'] = item['note'];
          }

          // Add variant_id if provided
          if (item['variant_id'] != null &&
              (item['variant_id'] as String).isNotEmpty) {
            itemData['variant_id'] = item['variant_id'];
          }

          debugPrint('  Item: ${itemData.toString()}');
          return itemData;
        }).toList(),
      };

      debugPrint('📦 Batch request body: $requestBody');
      debugPrint('📦 FULL REQUEST BODY JSON:');
      debugPrint(jsonEncode(requestBody));

      final response = await _dioClient.dio.post(
        '/stores/$storeId/orders/$orderId/items',
        data: requestBody,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('✅ All ${addItems.length} items added successfully');
        debugPrint('📤 Response: ${response.data}');

        return {
          'success': true,
          'message': 'Items added successfully',
          'data': response.data['data'] ?? response.data,
        };
      } else {
        throw Exception('Failed to add items: ${response.statusMessage}');
      }
    } on DioException catch (e) {
      debugPrint('❌ Error adding items: ${e.response?.statusCode}');
      throw Exception(e.response?.data['message'] ?? 'Failed to add items');
    }
  }

  Future<Map<String, dynamic>> markOrderAsPaid(
    String orderId,
    String method,
  ) async {
    try {
      final response = await _dioClient.dio.post(
        '/v1/orders/$orderId/paid',
        data: {'method': method},
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to mark order as paid');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to mark order as paid',
      );
    }
  }

  Future<Map<String, dynamic>> previewPayment(
    String orderId,
    String? promoCode, {
    String? splitId,
  }) async {
    try {
      final data = <String, dynamic>{'order_id': orderId};

      // Add split_id if provided
      if (splitId != null && splitId.isNotEmpty) {
        data['split_id'] = splitId;
      }

      // Add promo_code if provided
      if (promoCode != null && promoCode.isNotEmpty) {
        data['promo_code'] = promoCode;
      }

      final response = await _dioClient.dio.post(
        '/v2/payments/preview',
        data: data,
      );

      // Check if response indicates an error (even though status < 500)
      if (response.statusCode != null && response.statusCode! >= 400) {
        debugPrint('❌ Preview payment error response:');
        debugPrint('   - Status code: ${response.statusCode}');
        debugPrint('   - Response data: ${response.data}');

        String errorMessage = 'Failed to preview payment';
        if (response.data != null && response.data is Map) {
          final responseData = response.data as Map<String, dynamic>;
          errorMessage =
              responseData['message'] ?? responseData['error'] ?? errorMessage;
        }

        debugPrint('   - Extracted error message: $errorMessage');
        throw Exception(errorMessage);
      }

      return response.data;
    } on DioException catch (e) {
      // Debug logging
      debugPrint('❌ Preview payment DioException:');
      debugPrint('   - Status code: ${e.response?.statusCode}');
      debugPrint('   - Response data: ${e.response?.data}');
      debugPrint('   - Response data type: ${e.response?.data.runtimeType}');

      // Extract detailed error message from response
      String errorMessage = 'Failed to preview payment';
      if (e.response?.data != null) {
        if (e.response!.data is Map) {
          final responseData = e.response!.data as Map<String, dynamic>;
          debugPrint('   - Extracted message: ${responseData['message']}');
          errorMessage =
              responseData['message'] ?? responseData['error'] ?? errorMessage;
        } else {
          errorMessage = e.response!.data.toString();
        }
      }

      debugPrint('   - Final error message: $errorMessage');
      throw Exception(errorMessage);
    } catch (e) {
      // Catch any other exceptions
      debugPrint('❌ Preview payment general exception: $e');
      throw Exception('Failed to preview payment: ${e.toString()}');
    }
  }

  Future<Map<String, dynamic>> previewSplitPayment(
    String orderId,
    String splitId,
    String? promoCode,
  ) async {
    try {
      final data = <String, dynamic>{'order_id': orderId, 'split_id': splitId};

      // Add promo_code if provided
      if (promoCode != null && promoCode.isNotEmpty) {
        data['promo_code'] = promoCode;
      }

      final response = await _dioClient.dio.post(
        '/v2/payments/preview/split',
        data: data,
      );

      // Check if response indicates an error (even though status < 500)
      if (response.statusCode != null && response.statusCode! >= 400) {
        debugPrint('❌ Preview split payment error response:');
        debugPrint('   - Status code: ${response.statusCode}');
        debugPrint('   - Response data: ${response.data}');

        String errorMessage = 'Failed to preview split payment';
        if (response.data != null && response.data is Map) {
          final responseData = response.data as Map<String, dynamic>;
          errorMessage =
              responseData['message'] ?? responseData['error'] ?? errorMessage;
        }

        debugPrint('   - Extracted error message: $errorMessage');
        throw Exception(errorMessage);
      }

      return response.data;
    } on DioException catch (e) {
      // Debug logging
      debugPrint('❌ Preview split payment DioException:');
      debugPrint('   - Status code: ${e.response?.statusCode}');
      debugPrint('   - Response data: ${e.response?.data}');
      debugPrint('   - Response data type: ${e.response?.data.runtimeType}');

      // Extract detailed error message from response
      String errorMessage = 'Failed to preview split payment';
      if (e.response?.data != null) {
        if (e.response!.data is Map) {
          final responseData = e.response!.data as Map<String, dynamic>;
          debugPrint('   - Extracted message: ${responseData['message']}');
          errorMessage =
              responseData['message'] ?? responseData['error'] ?? errorMessage;
        } else {
          errorMessage = e.response!.data.toString();
        }
      }

      debugPrint('   - Final error message: $errorMessage');
      throw Exception(errorMessage);
    } catch (e) {
      // Catch any other exceptions
      debugPrint('❌ Preview split payment general exception: $e');
      throw Exception('Failed to preview split payment: ${e.toString()}');
    }
  }

  Future<Map<String, dynamic>> initiatePayment(
    String orderId,
    String method,
    num amount, [
    String? promoCode,
    String? splitId,
  ]) async {
    try {
      final data = {
        'order_id': orderId,
        'payment_method': method,
        'amount': amount,
      };

      // Add split_id if provided
      if (splitId != null && splitId.isNotEmpty) {
        data['split_id'] = splitId;
      }

      // Add promo_code if provided
      if (promoCode != null && promoCode.isNotEmpty) {
        data['promo_code'] = promoCode;
      }

      final response = await _dioClient.dio.post(
        '/v2/payments/initiate',
        data: data,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      // Handle non-success status codes that still return a response
      final errorMessage =
          response.data?['message'] ?? 'Failed to initiate payment';
      throw Exception(errorMessage);
    } on DioException catch (e) {
      final errorMessage =
          e.response?.data?['message'] ?? 'Failed to initiate payment';
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> markDishAsProcessing(String orderId) async {
    try {
      final response = await _dioClient.dio.post('/v1/orders/$orderId/process');
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to mark dish as processing');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to mark dish as processing',
      );
    }
  }

  Future<Map<String, dynamic>> markDishAsCompleted(String orderId) async {
    try {
      final response = await _dioClient.dio.post(
        '/v1/orders/$orderId/dish/completed',
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to mark dish as completed');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to mark dish as completed',
      );
    }
  }

  Future<Map<String, dynamic>> checkQrisStatus(String orderId) async {
    try {
      final response = await _dioClient.dio.get(
        '/v1/public/qris/orders/$orderId/status',
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to check QRIS status');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to check QRIS status',
      );
    }
  }

  // Split Bill APIs
  Future<Map<String, dynamic>> getSplits(String orderId) async {
    debugPrint('🌐 Repository: getSplits called for orderId: $orderId');
    try {
      debugPrint(
        '🌐 Repository: Making GET request to /v2/orders/$orderId/splits',
      );
      final response = await _dioClient.dio.get('/v2/orders/$orderId/splits');
      debugPrint(
        '🌐 Repository: getSplits response status: ${response.statusCode}',
      );
      debugPrint('🌐 Repository: getSplits response data: ${response.data}');
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get splits');
    } on DioException catch (e) {
      debugPrint('❌ Repository: getSplits DioException: ${e.response?.data}');
      throw Exception(e.response?.data['message'] ?? 'Failed to get splits');
    }
  }

  Future<Map<String, dynamic>> createSplits(
    String orderId,
    Map<String, dynamic> requestBody,
  ) async {
    debugPrint('🌐 Repository: createSplits called for orderId: $orderId');
    debugPrint('🌐 Repository: createSplits requestBody: $requestBody');
    try {
      final storeId = await _getStoreId();

      // Transform Flutter format to backend API format
      final splitBy = requestBody['split_by'] as String;
      final splits = requestBody['splits'] as List;

      // Build splits array for backend API
      final apiSplits = splits.asMap().entries.map((entry) {
        final index = entry.key;
        final split = entry.value as Map<String, dynamic>;

        if (splitBy == 'item') {
          // Per Item mode: use /split-bills endpoint
          final bill = <String, dynamic>{
            'label': split['name'] ?? 'Bill ${index + 1}',
          };

          bill['items'] =
              (split['items'] as List?)?.cast<Map<String, dynamic>>().map((
                item,
              ) {
                debugPrint(
                  '🔄 Item mapping: ${item['order_detail_id']}, quantity: ${item['quantity']}, unit_price: ${item['unit_price']}',
                );
                return {
                  'order_item_id': item['order_detail_id'],
                  'qty': item['quantity'],
                };
              }).toList() ??
              [];

          return bill;
        } else {
          // Per Amount mode: use /split-bill endpoint
          return {
            'id': (index + 1).toString(),
            'label': split['name'] ?? 'Bill ${index + 1}',
            'item_ids': [],
            'amount': split['total'],
          };
        }
      }).toList();

      // Choose endpoint based on split mode
      String endpoint;
      Map<String, dynamic> apiRequestBody;

      if (splitBy == 'item') {
        endpoint = '/split-bills'; // plural for per-item
        apiRequestBody = {'bills': apiSplits};
      } else {
        endpoint = '/split-bill'; // singular for per-amount
        apiRequestBody = {'split_by': splitBy, 'splits': apiSplits};
      }

      debugPrint(
        '🌐 Repository: Making POST request to /stores/$storeId/orders/$orderId$endpoint',
      );
      debugPrint('🌐 Repository: Transformed API body: $apiRequestBody');

      final response = await _dioClient.dio.post(
        '/stores/$storeId/orders/$orderId$endpoint',
        data: apiRequestBody,
      );

      debugPrint(
        '🌐 Repository: createSplits response status: ${response.statusCode}',
      );
      debugPrint('🌐 Repository: createSplits response data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to create splits');
    } on DioException catch (e) {
      debugPrint(
        '❌ Repository: createSplits DioException: ${e.response?.data}',
      );
      throw Exception(e.response?.data['message'] ?? 'Failed to create splits');
    }
  }

  Future<Map<String, dynamic>> markSplitAsComplimentary(
    String orderId,
    String splitId,
    String notes,
  ) async {
    try {
      final response = await _dioClient.dio.post(
        '/v2/orders/$orderId/splits/$splitId/complimentary',
        data: {'notes': notes},
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to mark split as complimentary');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to mark split as complimentary',
      );
    }
  }

  Future<Map<String, dynamic>> refundPayment(
    String paymentId,
    String reason,
    String pin,
  ) async {
    try {
      final response = await _dioClient.dio.post(
        '/v1/payments/$paymentId/refund',
        data: {'reason': reason, 'pin': pin},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to refund payment');
    } on DioException catch (e) {
      // Extract detailed error message
      String errorMessage = 'Failed to refund payment';
      if (e.response?.data != null) {
        if (e.response!.data is Map) {
          errorMessage =
              e.response!.data['message'] ??
              e.response!.data['error'] ??
              errorMessage;
        } else {
          errorMessage = e.response!.data.toString();
        }
      }
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> cancelOrder(
    String orderId,
    String reason,
    String pin,
  ) async {
    try {
      final response = await _dioClient.dio.post(
        '/v1/orders/$orderId/cancel',
        data: {'reason': reason, 'pin': pin},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to cancel order');
    } on DioException catch (e) {
      // Extract detailed error message
      String errorMessage = 'Failed to cancel order';
      if (e.response?.data != null) {
        if (e.response!.data is Map) {
          errorMessage =
              e.response!.data['message'] ??
              e.response!.data['error'] ??
              errorMessage;
        } else {
          errorMessage = e.response!.data.toString();
        }
      }
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> getCompletedOrders(
    String startDate,
    String endDate,
  ) async {
    try {
      final queryParams = {
        'status': 'COMPLETED',
        'start_date': startDate,
        'end_date': endDate,
        'limit': '100', // Get all completed orders in range
      };

      final response = await _dioClient.dio.get(
        '/v2/orders',
        queryParameters: queryParams,
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get completed orders');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get completed orders',
      );
    }
  }

  Future<Map<String, dynamic>> getCashierReport(
    String startDate,
    String endDate,
  ) async {
    try {
      final queryParams = {'start_date': startDate, 'end_date': endDate};

      final response = await _dioClient.dio.get(
        '/v2/orders/report/cashier',
        queryParameters: queryParams,
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get cashier report');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get cashier report',
      );
    }
  }

  Future<Map<String, dynamic>> getSalesReport(
    String startDate,
    String endDate,
  ) async {
    try {
      final queryParams = {'start_date': startDate, 'end_date': endDate};

      final response = await _dioClient.dio.get(
        '/v2/orders/report',
        queryParameters: queryParams,
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get sales report');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get sales report',
      );
    }
  }

  Future<Map<String, dynamic>> cancelItem(
    String orderId,
    String itemId,
    String reason,
    String pin, {
    int? quantity,
  }) async {
    try {
      final data = <String, dynamic>{'reason': reason, 'pin': pin};

      // Add quantity if provided for partial cancellation
      if (quantity != null) {
        data['quantity'] = quantity;
      }

      final response = await _dioClient.dio.post(
        '/v1/orders/$orderId/items/$itemId/cancel/qty',
        data: data,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to cancel item');
    } on DioException catch (e) {
      // Extract detailed error message
      String errorMessage = 'Failed to cancel item';
      if (e.response?.data != null) {
        if (e.response!.data is Map) {
          errorMessage =
              e.response!.data['message'] ??
              e.response!.data['error'] ??
              errorMessage;
        } else {
          errorMessage = e.response!.data.toString();
        }
      }
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> getPrinterOrders({
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final queryParams = {'page': page.toString(), 'limit': limit.toString()};

      final response = await _dioClient.dio.get(
        '/v2/orders/printer',
        queryParameters: queryParams,
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get printer orders');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get printer orders',
      );
    }
  }

  // Grouped Payment APIs - Following the correct API flow
  Future<Map<String, dynamic>> createPaymentGroup(List<String> orderIds) async {
    try {
      final data = {'order_ids': orderIds};

      final response = await _dioClient.dio.post('/v2/groups', data: data);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to create payment group');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to create payment group',
      );
    }
  }

  Future<Map<String, dynamic>> previewGroupedPayment(
    List<String> orderIds,
    String? promoCode,
  ) async {
    try {
      final data = <String, dynamic>{'order_ids': orderIds};

      // Only add promo_code if it's not null and not empty
      if (promoCode != null && promoCode.isNotEmpty) {
        data['promo_code'] = promoCode;
      }

      final response = await _dioClient.dio.post(
        '/v2/payments/preview/group',
        data: data,
      );

      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to preview grouped payment');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to preview grouped payment',
      );
    }
  }

  Future<Map<String, dynamic>> initiateGroupedPayment(
    List<String> orderIds,
    String method,
    num amount,
    String? promoCode,
  ) async {
    try {
      final data = <String, dynamic>{
        'order_ids': orderIds,
        'payment_method': method,
        'amount': amount,
      };

      // Only add promo_code if it's not null and not empty
      if (promoCode != null && promoCode.isNotEmpty) {
        data['promo_code'] = promoCode;
      }

      final response = await _dioClient.dio.post(
        '/v2/payments/group/initiate',
        data: data,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to initiate grouped payment');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to initiate grouped payment',
      );
    }
  }

  Future<Map<String, dynamic>> getGroupedCloseBill(String groupId) async {
    try {
      final response = await _dioClient.dio.get(
        '/v2/groups/$groupId/close/bill',
      );

      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get grouped close bill');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get grouped close bill',
      );
    }
  }

  // Open Bill and Close Bill APIs
  Future<Map<String, dynamic>> getOpenBill(String orderId) async {
    try {
      final response = await _dioClient.dio.post('/v2/orders/$orderId/open');

      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get open bill');
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to get open bill');
    }
  }

  Future<Map<String, dynamic>> getCloseBill(String orderId) async {
    try {
      final response = await _dioClient.dio.get('/v2/orders/$orderId/close');

      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get close bill');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get close bill',
      );
    }
  }

  // Table Management APIs
  Future<Map<String, dynamic>> getTables() async {
    try {
      final storeId = await _getStoreId();

      debugPrint('📤 GET /tables?store_id=$storeId');
      final response = await _dioClient.dio.get(
        '/tables',
        queryParameters: {'store_id': storeId},
      );
      debugPrint('✅ ${response.statusCode} /tables');
      debugPrint('📊 Response data: ${response.data}');

      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to get tables');
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /tables');
      debugPrint('❌ Error: ${e.response?.data}');
      throw Exception(e.response?.data['message'] ?? 'Failed to get tables');
    }
  }

  Future<Map<String, dynamic>> addPayment({
    required String orderId,
    required String paymentMethodId,
    required String amount, // Keep as string for voucher validation
    dynamic tenderedAmount, // Allow numeric types
    dynamic changeAmount, // Allow numeric types
    String? voucherCode,
    String? billId, // Add bill_id for split bill payment
  }) async {
    try {
      final storeId = await _getStoreId();

      final data = <String, dynamic>{
        'payment_method_id': paymentMethodId,
        'amount': amount,
        'tendered_amount': tenderedAmount,
        'change_amount': changeAmount,
      };

      // Add voucher_code if provided
      if (voucherCode != null && voucherCode.isNotEmpty) {
        data['voucher_code'] = voucherCode;
      }

      // Add bill_id if provided (for split bill payment)
      if (billId != null && billId.isNotEmpty) {
        data['bill_id'] = billId;
      }

      debugPrint('📤 POST /stores/$storeId/orders/$orderId/payments');
      debugPrint('📦 Request body: $data');

      final response = await _dioClient.dio.post(
        '/stores/$storeId/orders/$orderId/payments',
        data: data,
      );

      debugPrint(
        '✅ ${response.statusCode} /stores/$storeId/orders/$orderId/payments',
      );
      debugPrint('📊 Response data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }

      final errorMessage = response.data?['message'] ?? 'Failed to add payment';
      throw Exception(errorMessage);
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/.../orders/.../payments');
      debugPrint('❌ Error: ${e.response?.data}');
      final errorMessage =
          e.response?.data?['message'] ?? 'Failed to add payment';
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> transferTable(
    String orderId,
    String newTableId,
  ) async {
    try {
      final storeId = await _getStoreId();

      debugPrint('📤 POST /stores/$storeId/orders/$orderId/transfer-table');
      debugPrint('📦 Request body: {"new_table_id": "$newTableId"}');

      final response = await _dioClient.dio.post(
        '/stores/$storeId/orders/$orderId/transfer-table',
        data: {'new_table_id': newTableId},
      );

      debugPrint(
        '✅ ${response.statusCode} /stores/$storeId/orders/$orderId/transfer-table',
      );
      debugPrint('📊 Response: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to transfer table');
    } on DioException catch (e) {
      debugPrint(
        '❌ ${e.response?.statusCode} /stores/.../orders/.../transfer-table',
      );
      debugPrint('❌ Error response: ${e.response?.data}');
      String errorMessage = 'Failed to transfer table';
      if (e.response?.data != null && e.response!.data is Map) {
        errorMessage = e.response!.data['message'] ?? errorMessage;
      }
      throw Exception(errorMessage);
    }
  }

  /// Merge multiple orders into one order
  /// sourceOrderIds: List of order IDs to merge from (will be merged into first order)
  Future<Map<String, dynamic>> mergeOrders(List<String> orderIds) async {
    try {
      if (orderIds.length < 2) {
        throw Exception('At least 2 orders are required to merge');
      }

      final storeId = await _getStoreId();

      // First order becomes the target, rest are sources
      final targetOrderId = orderIds.first;
      final sourceOrderIds = orderIds.skip(1).toList();

      debugPrint('📤 POST /stores/$storeId/orders/merge');
      debugPrint(
        '📦 Merging ${sourceOrderIds.length} order(s) into $targetOrderId',
      );

      // Merge orders one by one
      Map<String, dynamic>? lastResponse;
      for (final sourceOrderId in sourceOrderIds) {
        final requestBody = {
          'target_order_id': targetOrderId,
          'source_order_id': sourceOrderId,
        };

        debugPrint('📦 Request body: $requestBody');

        final response = await _dioClient.dio.post(
          '/stores/$storeId/orders/merge',
          data: requestBody,
        );

        debugPrint('✅ ${response.statusCode} /stores/$storeId/orders/merge');
        debugPrint('📊 Merged $sourceOrderId into $targetOrderId');

        lastResponse = response.data;
      }

      if (lastResponse != null) {
        return lastResponse;
      }

      throw Exception('Failed to merge orders');
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} /stores/.../orders/merge');
      debugPrint('❌ Error response: ${e.response?.data}');
      String errorMessage = 'Failed to merge orders';
      if (e.response?.data != null && e.response!.data is Map) {
        errorMessage = e.response!.data['message'] ?? errorMessage;
      }
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> getTodayStatistics() async {
    try {
      final storeId = await _getStoreId();

      debugPrint('📤 GET /stores/$storeId/orders/statistics/today');
      final response = await _dioClient.dio.get(
        '/stores/$storeId/orders/statistics/today',
      );
      debugPrint(
        '✅ ${response.statusCode} /stores/$storeId/orders/statistics/today',
      );
      debugPrint('📦 Response data: ${response.data}');

      if (response.statusCode == 200) {
        // Extract data from wrapper: {success: true, data: {...}}
        final responseData = response.data;
        if (responseData is Map && responseData.containsKey('data')) {
          debugPrint('📊 Extracted stats: ${responseData['data']}');
          return Map<String, dynamic>.from(responseData['data']);
        }
        return responseData;
      }
      throw Exception('Failed to get today statistics');
    } on DioException catch (e) {
      debugPrint(
        '❌ ${e.response?.statusCode} /stores/.../orders/statistics/today',
      );
      throw Exception(
        e.response?.data['message'] ?? 'Failed to get today statistics',
      );
    }
  }

  // Transfer items between orders
  Future<Map<String, dynamic>> transferItems({
    required String sourceOrderId,
    required String targetOrderId,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final storeId = await _getStoreId();

      final requestBody = <String, dynamic>{
        'source_order_id': sourceOrderId,
        'target_order_id': targetOrderId,
        'items': items,
      };

      debugPrint(
        '📤 POST /stores/$storeId/orders/$sourceOrderId/transfer-item',
      );
      debugPrint('📦 Request body: $requestBody');

      final response = await _dioClient.dio.post(
        '/stores/$storeId/orders/$sourceOrderId/transfer-item',
        data: requestBody,
      );

      debugPrint(
        '✅ ${response.statusCode} /stores/$storeId/orders/$sourceOrderId/transfer-item',
      );
      debugPrint('📦 Response: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }

      final errorMessage =
          response.data?['message'] ?? 'Failed to transfer items';
      throw Exception(errorMessage);
    } on DioException catch (e) {
      debugPrint('❌ ${e.response?.statusCode} Error transferring items');
      final errorMessage =
          e.response?.data?['message'] ?? 'Failed to transfer items';
      throw Exception(errorMessage);
    }
  }
}
