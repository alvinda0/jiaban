import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/dio_client.dart';
import '../../core/constants/api_constants.dart';
import '../models/tax/tax_model.dart';

class TaxRepository {
  final DioClient _dioClient;

  TaxRepository(this._dioClient);

  // Get store_id from SharedPreferences
  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found. Please login again.');
    }
    return storeId;
  }

  // Get public tax rules (no auth required)
  Future<TaxRuleResponse> getPublicTaxRules() async {
    try {
      final storeId = await _getStoreId();
      
      final response = await _dioClient.dio.get(
        '/public/stores/$storeId/taxes',
      );

      return TaxRuleResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load tax rules');
    }
  }

  // Get all tax rules
  Future<TaxRuleResponse> getTaxRules() async {
    try {
      final storeId = await _getStoreId();
      
      final response = await _dioClient.dio.get(
        ApiConstants.taxes(storeId),
      );

      return TaxRuleResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load tax rules');
    }
  }

  // Get active tax rules only
  Future<TaxRuleResponse> getActiveTaxRules() async {
    try {
      final storeId = await _getStoreId();
      
      final response = await _dioClient.dio.get(
        ApiConstants.taxes(storeId),
        queryParameters: {'active_only': 'true'},
      );

      return TaxRuleResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load active tax rules');
    }
  }

  // Get single tax rule
  Future<SingleTaxRuleResponse> getTaxRule(String id) async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.get(
        ApiConstants.taxById(storeId, id),
      );

      return SingleTaxRuleResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to load tax rule');
    }
  }

  // Create tax rule
  Future<SingleTaxRuleResponse> createTaxRule({
    required String code, // 'PB1' or 'SC'
    required String name,
    required double rate,
    int applyDineIn = 1,
    int applyTakeAway = 1,
    int applyDelivery = 1,
    int includeScInBase = 0,
    int isActive = 1,
  }) async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.post(
        ApiConstants.taxes(storeId),
        data: {
          'code': code,
          'name': name,
          'rate': rate,
          'apply_dine_in': applyDineIn,
          'apply_take_away': applyTakeAway,
          'apply_delivery': applyDelivery,
          'include_sc_in_base': includeScInBase,
          'is_active': isActive,
        },
      );

      return SingleTaxRuleResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to create tax rule');
    }
  }

  // Update tax rule
  Future<SingleTaxRuleResponse> updateTaxRule({
    required String id,
    String? name,
    double? rate,
    int? applyDineIn,
    int? applyTakeAway,
    int? applyDelivery,
    int? includeScInBase,
    int? isActive,
  }) async {
    try {
      final storeId = await _getStoreId();

      final data = <String, dynamic>{};
      if (name != null) data['name'] = name;
      if (rate != null) data['rate'] = rate;
      if (applyDineIn != null) data['apply_dine_in'] = applyDineIn;
      if (applyTakeAway != null) data['apply_take_away'] = applyTakeAway;
      if (applyDelivery != null) data['apply_delivery'] = applyDelivery;
      if (includeScInBase != null) data['include_sc_in_base'] = includeScInBase;
      if (isActive != null) data['is_active'] = isActive;

      final response = await _dioClient.dio.put(
        ApiConstants.taxById(storeId, id),
        data: data,
      );

      return SingleTaxRuleResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to update tax rule');
    }
  }

  // Delete tax rule
  Future<void> deleteTaxRule(String id) async {
    try {
      final storeId = await _getStoreId();

      final response = await _dioClient.dio.delete(
        ApiConstants.taxById(storeId, id),
      );

      if (response.statusCode != 200 || response.data['success'] != true) {
        throw Exception(
            response.data['message'] ?? 'Failed to delete tax rule');
      }
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to delete tax rule');
    }
  }
}
