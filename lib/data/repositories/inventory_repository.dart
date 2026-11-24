import 'package:dio/dio.dart';
import '../../core/network/dio_client.dart';
import '../models/inventory/inventory_response.dart';
import '../models/inventory/stock_opname_model.dart';

class InventoryRepository {
  final DioClient _dioClient;

  InventoryRepository(this._dioClient);

  Future<InventoryResponse> getInventories({
    int page = 1,
    int limit = 10,
    String? search,
    String? sort,
  }) async {
    try {
      final queryParams = {
        'page': page,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      };

      final response = await _dioClient.dio.get(
        '/v1/inventories',
        queryParameters: queryParams,
      );

      return InventoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to load inventories');
    }
  }

  Future<void> createInventory(Map<String, dynamic> data) async {
    try {
      final response = await _dioClient.dio.post(
        '/v1/inventories',
        data: data,
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(response.data['message'] ?? 'Failed to create inventory');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to create inventory');
    }
  }

  Future<SingleInventoryResponse> updateInventory({
    required String id,
    required String name,
    required num quantity,
    required String unit,
    required num minimumStock,
  }) async {
    try {
      final response = await _dioClient.dio.put(
        '/v1/inventories/$id',
        data: {
          'name': name,
          'quantity': quantity,
          'unit': unit,
          'minimum_stock': minimumStock,
        },
      );

      return SingleInventoryResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to update inventory');
    }
  }

  Future<void> deleteInventory(String id) async {
    try {
      final response = await _dioClient.dio.delete('/v1/inventories/$id');

      if (response.statusCode != 200 || response.data['success'] != true) {
        throw Exception(response.data['message'] ?? 'Failed to delete inventory');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to delete inventory');
    }
  }

  Future<StockOpnameResponse> getStockOpnameSummary({
    String? startDate,
    String? endDate,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (startDate != null && startDate.isNotEmpty) {
        queryParams['start'] = startDate;
      }
      if (endDate != null && endDate.isNotEmpty) {
        queryParams['end'] = endDate;
      }

      final response = await _dioClient.dio.get(
        '/v1/inventories/stock-opnames/summary',
        queryParameters: queryParams,
      );

      return StockOpnameResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to load stock opname summary');
    }
  }

  Future<void> createStockOpname({
    required String inventoryId,
    required num quantity,
    required String unit,
    String? notes,
    String? date,
  }) async {
    try {
      final data = <String, dynamic>{
        'quantity': quantity,
        'unit': unit,
      };
      
      if (notes != null && notes.isNotEmpty) {
        data['notes'] = notes;
      }
      
      if (date != null && date.isNotEmpty) {
        data['date'] = date;
      }

      final response = await _dioClient.dio.post(
        '/v1/inventories/$inventoryId/stock-opnames',
        data: data,
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(response.data['message'] ?? 'Failed to create stock opname');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to create stock opname');
    }
  }

  Future<String> exportStockOpname({
    String? startDate,
    String? endDate,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (startDate != null && startDate.isNotEmpty) {
        queryParams['start'] = startDate;
      }
      if (endDate != null && endDate.isNotEmpty) {
        queryParams['end'] = endDate;
      }

      final response = await _dioClient.dio.post(
        '/v1/inventories/stock-opnames/export',
        queryParameters: queryParams,
        options: Options(
          responseType: ResponseType.bytes,
        ),
      );

      return String.fromCharCodes(response.data);
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to export stock opname');
    }
  }
}
