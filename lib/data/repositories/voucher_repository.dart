import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/voucher/voucher_model.dart';
import '../models/voucher/voucher_validation_response.dart';

class VoucherRepository {
  final Dio _dio;

  VoucherRepository(this._dio);

  // Get store_id from SharedPreferences
  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found. Please login again.');
    }
    return storeId;
  }

  // Get all vouchers
  Future<List<VoucherModel>> getVouchers() async {
    try {
      final storeId = await _getStoreId();

      final response = await _dio.get(
        '/vouchers',
        queryParameters: {'store_id': storeId},
      );

      // Response: { success: true, data: [...] }
      final List<dynamic> data = response.data['data'] ?? [];
      return data.map((json) => VoucherModel.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to load vouchers: $e');
    }
  }

  // Get single voucher by ID
  Future<VoucherModel> getVoucher(String id) async {
    try {
      final response = await _dio.get('/vouchers/$id');

      // Response: { success: true, data: {...} }
      return VoucherModel.fromJson(response.data['data']);
    } catch (e) {
      throw Exception('Failed to load voucher: $e');
    }
  }

  // Create new voucher
  Future<VoucherModel> createVoucher({
    required String code,
    required String name,
    String? description,
    required String type, // 'discount' or 'bundle'
    String? discountType, // 'percentage' or 'fixed'
    double? discountValue,
    String? bundleProductId,
    int? bundleQty,
    double? bundlePrice,
    double? minPurchase,
    double? maxDiscount,
    int? usageLimit,
    int? usagePerUser,
    required String validFrom,
    required String validUntil,
    int isActive = 1,
  }) async {
    try {
      final storeId = await _getStoreId();

      final data = <String, dynamic>{
        'store_id': storeId,
        'code': code,
        'name': name,
        'type': type,
        'valid_from': validFrom,
        'valid_until': validUntil,
        'is_active': isActive,
      };

      // Optional fields
      if (description != null && description.isNotEmpty) {
        data['description'] = description;
      }
      if (minPurchase != null) {
        data['min_purchase'] = minPurchase;
      }
      if (usageLimit != null) {
        data['usage_limit'] = usageLimit;
      }
      if (usagePerUser != null) {
        data['usage_per_user'] = usagePerUser;
      }

      // Discount-specific fields
      if (type == 'discount') {
        data['discount_type'] = discountType;
        data['discount_value'] = discountValue;
        if (maxDiscount != null) {
          data['max_discount'] = maxDiscount;
        }
      }

      // Bundle-specific fields
      if (type == 'bundle') {
        data['bundle_product_id'] = bundleProductId;
        data['bundle_qty'] = bundleQty;
        data['bundle_price'] = bundlePrice;
      }

      final response = await _dio.post('/vouchers', data: data);

      // Response: { success: true, data: {...} }
      return VoucherModel.fromJson(response.data['data']);
    } catch (e) {
      throw Exception('Failed to create voucher: $e');
    }
  }

  // Update existing voucher
  Future<VoucherModel> updateVoucher({
    required String id,
    String? code,
    String? name,
    String? description,
    String? type,
    String? discountType,
    double? discountValue,
    String? bundleProductId,
    int? bundleQty,
    double? bundlePrice,
    double? minPurchase,
    double? maxDiscount,
    int? usageLimit,
    int? usagePerUser,
    String? validFrom,
    String? validUntil,
    int? isActive,
  }) async {
    try {
      final data = <String, dynamic>{};

      // Only include fields that are provided
      if (code != null) data['code'] = code;
      if (name != null) data['name'] = name;
      if (description != null) data['description'] = description;
      if (type != null) data['type'] = type;
      if (discountType != null) data['discount_type'] = discountType;
      if (discountValue != null) data['discount_value'] = discountValue;
      if (bundleProductId != null) data['bundle_product_id'] = bundleProductId;
      if (bundleQty != null) data['bundle_qty'] = bundleQty;
      if (bundlePrice != null) data['bundle_price'] = bundlePrice;
      if (minPurchase != null) data['min_purchase'] = minPurchase;
      if (maxDiscount != null) data['max_discount'] = maxDiscount;
      if (usageLimit != null) data['usage_limit'] = usageLimit;
      if (usagePerUser != null) data['usage_per_user'] = usagePerUser;
      if (validFrom != null) data['valid_from'] = validFrom;
      if (validUntil != null) data['valid_until'] = validUntil;
      if (isActive != null) data['is_active'] = isActive;

      final response = await _dio.put('/vouchers/$id', data: data);

      // Response: { success: true, data: {...} }
      return VoucherModel.fromJson(response.data['data']);
    } catch (e) {
      throw Exception('Failed to update voucher: $e');
    }
  }

  // Delete voucher
  Future<void> deleteVoucher(String id) async {
    try {
      await _dio.delete('/vouchers/$id');
    } catch (e) {
      throw Exception('Failed to delete voucher: $e');
    }
  }

  // Validate voucher (for cart checkout)
  // Request body:
  // {
  //   "code": "MINUMAN",
  //   "cart": {
  //     "subtotal": 77000,
  //     "items": [
  //       {
  //         "product_id": "362ffe03-c7c6-4d23-91b0-af59af8ff560",
  //         "category_id": "f710de0c-b399-44bc-8f22-837ea0961130",
  //         "quantity": 2,
  //         "price": "12000.00"
  //       },
  //       ...
  //     ]
  //   }
  // }
  Future<VoucherValidationResponse> validateVoucher({
    required String code,
    required Map<String, dynamic> cart,
  }) async {
    try {
      final data = {'code': code, 'cart': cart};

      final response = await _dio.post('/vouchers/validate', data: data);

      // Response:
      // {
      //   "success": true,
      //   "message": "Voucher is valid",
      //   "data": {
      //     "voucher": {
      //       "id": "...",
      //       "code": "MINUMAN",
      //       "name": "minuman",
      //       "type": "discount",
      //       "discount_type": "percentage",
      //       "bundle_product_id": null,
      //       "bundle_qty": null,
      //       "scope_type": "category",
      //       "scope_info": [
      //         {
      //           "id": "f710de0c-b399-44bc-8f22-837ea0961130",
      //           "name": "Minuman (喝)"
      //         }
      //       ]
      //     },
      //     "discount": 7200,
      //     "applicable_items_count": 1,
      //     "applicable_subtotal": 24000,
      //     "bundleApplied": false,
      //     "bundleItemCount": 0,
      //     "finalTotal": 69800
      //   }
      // }
      return VoucherValidationResponse.fromJson(response.data);
    } catch (e) {
      throw Exception('Failed to validate voucher: $e');
    }
  }
}
