import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/api_constants.dart';
import '../models/sales/sales_report_model.dart';

class SalesRepository {
  final String baseUrl;

  SalesRepository({String? baseUrl})
      : baseUrl = baseUrl ?? ApiConstants.baseUrl;

  Future<SalesReportModel> getSalesReport({
    required String dateFrom,
    required String dateTo,
    String? timeFrom,
    String? timeTo,
  }) async {
    try {
      // Get token from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token == null) {
        throw Exception('No authentication token found');
      }

      // Get store ID from SharedPreferences
      final storeId = prefs.getString('store_id');
      if (storeId == null) {
        throw Exception('Store ID not found');
      }

      // Build query parameters
      final queryParams = {
        'date_from': dateFrom,
        'date_to': dateTo,
        if (timeFrom != null) 'time_from': timeFrom,
        if (timeTo != null) 'time_to': timeTo,
      };

      final uri = Uri.parse('$baseUrl/stores/$storeId/sales/report')
          .replace(queryParameters: queryParams);

      print('🌐 Sales API Request:');
      print('   URL: $uri');
      print('   Headers: Authorization: Bearer ${token.substring(0, 20)}...');

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      print('📥 Sales API Response:');
      print('   Status: ${response.statusCode}');
      print('   Body: ${response.body.substring(0, response.body.length > 500 ? 500 : response.body.length)}...');

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        
        if (jsonResponse['success'] == true) {
          try {
            print('📦 Parsing sales report data...');
            final report = SalesReportModel.fromJson(jsonResponse['data']);
            print('✅ Sales report parsed successfully');
            return report;
          } catch (e, stackTrace) {
            print('❌ Error parsing sales report:');
            print('   Error: $e');
            print('   Stack: $stackTrace');
            print('   Raw data: ${jsonResponse['data']}');
            rethrow;
          }
        } else {
          throw Exception(
              jsonResponse['message'] ?? 'Failed to get sales report');
        }
      } else {
        final errorBody = json.decode(response.body);
        throw Exception(errorBody['message'] ?? 'Failed to get sales report');
      }
    } catch (e) {
      print('❌ Sales API Error: $e');
      throw Exception('Error getting sales report: $e');
    }
  }

  /// Get sales by payment method
  Future<List<SalesPaymentMethodItem>> getSalesByPaymentMethod({
    required String dateFrom,
    required String dateTo,
    String? timeFrom,
    String? timeTo,
  }) async {
    try {
      // Get token from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token == null) {
        throw Exception('No authentication token found');
      }

      // Get store ID from SharedPreferences
      final storeId = prefs.getString('store_id');
      if (storeId == null) {
        throw Exception('Store ID not found');
      }

      final queryParams = {
        'date_from': dateFrom,
        'date_to': dateTo,
        if (timeFrom != null) 'time_from': timeFrom,
        if (timeTo != null) 'time_to': timeTo,
      };

      final uri = Uri.parse('$baseUrl/stores/$storeId/sales/payment-methods')
          .replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        
        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as List<dynamic>;
          return data
              .map((item) => SalesPaymentMethodItem.fromJson(item))
              .toList();
        } else {
          throw Exception(
              jsonResponse['message'] ?? 'Failed to get payment methods');
        }
      } else {
        final errorBody = json.decode(response.body);
        throw Exception(errorBody['message'] ?? 'Failed to get payment methods');
      }
    } catch (e) {
      throw Exception('Error getting payment methods: $e');
    }
  }

  /// Get top selling products
  Future<List<SalesProductItem>> getTopProducts({
    required String dateFrom,
    required String dateTo,
    String? timeFrom,
    String? timeTo,
    int limit = 20,
  }) async {
    try {
      // Get token from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token == null) {
        throw Exception('No authentication token found');
      }

      // Get store ID from SharedPreferences
      final storeId = prefs.getString('store_id');
      if (storeId == null) {
        throw Exception('Store ID not found');
      }

      final queryParams = {
        'date_from': dateFrom,
        'date_to': dateTo,
        if (timeFrom != null) 'time_from': timeFrom,
        if (timeTo != null) 'time_to': timeTo,
        'limit': limit.toString(),
      };

      final uri = Uri.parse('$baseUrl/stores/$storeId/sales/top-products')
          .replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        
        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as List<dynamic>;
          return data.map((item) => SalesProductItem.fromJson(item)).toList();
        } else {
          throw Exception(
              jsonResponse['message'] ?? 'Failed to get top products');
        }
      } else {
        final errorBody = json.decode(response.body);
        throw Exception(errorBody['message'] ?? 'Failed to get top products');
      }
    } catch (e) {
      throw Exception('Error getting top products: $e');
    }
  }
}
