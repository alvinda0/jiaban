import 'package:dio/dio.dart';
import '../models/api_key/api_key_model.dart';
import '../../core/network/dio_client.dart';

class ApiKeyRepository {
  final DioClient _dioClient;

  ApiKeyRepository(this._dioClient);

  Future<ApiKeyResponse> getApiKeys() async {
    try {
      final response = await _dioClient.dio.get('/v1/api-keys');
      if (response.statusCode == 200) {
        return ApiKeyResponse.fromJson(response.data);
      }
      throw Exception('Failed to get API keys');
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to get API keys');
    }
  }

  Future<Map<String, dynamic>> createApiKey(Map<String, dynamic> data) async {
    try {
      final response = await _dioClient.dio.post('/v1/api-keys', data: data);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to create API key');
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to create API key');
    }
  }

  Future<Map<String, dynamic>> updateApiKey(String id, Map<String, dynamic> data) async {
    try {
      final response = await _dioClient.dio.put('/v1/api-keys/$id', data: data);
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to update API key');
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to update API key');
    }
  }

  Future<void> deleteApiKey(String id) async {
    try {
      final response = await _dioClient.dio.delete('/v1/api-keys/$id');
      if (response.statusCode != 200) {
        throw Exception('Failed to delete API key');
      }
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to delete API key');
    }
  }

  Future<Map<String, dynamic>> toggleApiKeyStatus(String id) async {
    try {
      final response = await _dioClient.dio.patch('/v1/api-keys/$id/toggle');
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to toggle API key status');
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to toggle API key status');
    }
  }
}
