import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/tables/qr_code_model.dart';

class QrCodeRepository {
  final Dio _dio;

  QrCodeRepository(this._dio);

  // Get store_id from SharedPreferences
  Future<String> _getStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    final storeId = prefs.getString('store_id');
    if (storeId == null || storeId.isEmpty) {
      throw Exception('Store ID not found. Please login again.');
    }
    return storeId;
  }

  Future<QrCodeResponse> getQrCodes({int page = 1, int limit = 100, String? search}) async {
    try {
      final storeId = await _getStoreId();

      final queryParams = <String, dynamic>{
        'page': page,
        'limit': limit,
      };
      
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }

      final response = await _dio.get('/stores/$storeId/tables', queryParameters: queryParams);
      return QrCodeResponse.fromJson(response.data);
    } catch (e) {
      throw Exception('Failed to load tables: $e');
    }
  }

  Future<List<QrCodeModel>> createQrCodesBulk({
    required int tableCount,
    required int startNumber,
    required String prefix,
    required String serviceType,
    required String type,
    required String menuUrl,
    String? expiresAt,
  }) async {
    try {
      final storeId = await _getStoreId();

      // Build tables array
      final tables = <Map<String, dynamic>>[];
      for (int i = 0; i < tableCount; i++) {
        final number = '$prefix${startNumber + i}';
        tables.add({
          'number': number,
          'type': _mapServiceTypeToTableType(prefix, serviceType),
          'qr_url': '$menuUrl?table=$number&store_id=$storeId',
        });
      }

      final data = {
        'tables': tables,
      };

      final response = await _dio.post('/stores/$storeId/tables', data: data);
      
      // Response dari backend: { success: true, data: { tables: [...], grouped: {...} } }
      final responseData = response.data['data'];
      final List<dynamic> tablesData = responseData['tables'] ?? [];
      
      return tablesData.map((table) => QrCodeModel.fromJson(table)).toList();
    } catch (e) {
      throw Exception('Failed to create tables: $e');
    }
  }

  String _mapServiceTypeToTableType(String prefix, String serviceType) {
    // Mapping berdasarkan prefix
    if (prefix.toUpperCase() == 'A') return 'reguler';
    if (prefix.toUpperCase() == 'B') return 'lantai2';
    if (prefix.toUpperCase().startsWith('T')) return 'takeaway';
    if (prefix.toUpperCase() == 'V') return 'vvip';
    return 'reguler';
  }

  Future<void> deleteQrCode(String id) async {
    try {
      final storeId = await _getStoreId();
      await _dio.delete('/stores/$storeId/tables/$id');
    } catch (e) {
      throw Exception('Failed to delete table: $e');
    }
  }
}
