import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../core/network/dio_client.dart';
import '../models/promotion/promotion_model.dart';
import '../models/promotion/promo_validation_response.dart';

class PromotionRepository {
  final DioClient _dioClient;

  PromotionRepository(this._dioClient);

  Future<Map<String, dynamic>> getPromotions({
    int page = 1,
    int limit = 10,
    String? search,
    String? status,
  }) async {
    try {
      final queryParams = {
        'page': page,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search,
        if (status != null && status.isNotEmpty) 'status': status,
      };

      final response = await _dioClient.dio.get(
        '/v1/promotions',
        queryParameters: queryParams,
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List<dynamic> data = response.data['data'] ?? [];
        final promotions = data
            .map((json) => PromotionModel.fromJson(json))
            .toList();
        final metadata = PromotionMetadata.fromJson(
          response.data['metadata'] ?? {},
        );

        return {'promotions': promotions, 'metadata': metadata};
      } else {
        throw Exception(
          response.data['message'] ?? 'Failed to load promotions',
        );
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Network error');
    }
  }

  Future<PromotionModel> createPromotion(Map<String, dynamic> data) async {
    final response = await _dioClient.dio.post('/v1/promotions', data: data);

    if ((response.statusCode == 200 || response.statusCode == 201) &&
        response.data['success'] == true) {
      return PromotionModel.fromJson(response.data['data']);
    } else {
      throw Exception(response.data['message'] ?? 'Failed to create promotion');
    }
  }

  Future<void> deletePromotion(String id) async {
    try {
      final response = await _dioClient.dio.delete('/v1/promotions/$id');

      if (response.statusCode != 200 || response.data['success'] != true) {
        throw Exception(
          response.data['message'] ?? 'Failed to delete promotion',
        );
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Network error');
    }
  }

  Future<PromoValidationResponse> validatePromoCode(
    String code, {
    Map<String, dynamic>? cart,
  }) async {
    try {
      // Prepare request body
      final requestBody = {'code': code, if (cart != null) 'cart': cart};

      debugPrint('📡 Validating promo code: $code');
      debugPrint('📤 POST /vouchers/validate');
      debugPrint('📋 Request body: $requestBody');

      final response = await _dioClient.dio.post(
        '/vouchers/validate', // ✅ Remove /api prefix (baseUrl already includes it)
        data: requestBody,
      );

      debugPrint('✅ Promo validation response: ${response.statusCode}');
      debugPrint('📦 Response: ${response.data}');

      if (response.statusCode == 200 && response.data['success'] == true) {
        return PromoValidationResponse.fromJson(response.data);
      } else {
        return PromoValidationResponse(
          success: false,
          message: response.data['message'] ?? 'Promo code not valid',
        );
      }
    } on DioException catch (e) {
      debugPrint(
        '❌ DioException: ${e.response?.statusCode} - ${e.response?.data}',
      );

      if (e.response?.statusCode == 404) {
        return PromoValidationResponse(
          success: false,
          message: e.response?.data['message'] ?? 'Promo code not found',
        );
      }

      throw Exception(
        e.response?.data['message'] ?? 'Failed to validate promo code',
      );
    } catch (e) {
      debugPrint('❌ Error validating promo: $e');
      throw Exception('Failed to validate promo code: $e');
    }
  }
}
