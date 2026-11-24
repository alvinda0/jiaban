import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/login/login_request.dart';
import '../models/login/login_response.dart';
import '../models/user_response.dart';
import '../../core/network/dio_client.dart';
import '../../core/utils/jwt_helper.dart';

class AuthRepository {
  final DioClient _dioClient;

  AuthRepository(this._dioClient);

  Future<LoginResponse> login(LoginRequest request) async {
    try {
      final response = await _dioClient.dio.post(
        '/auth/login',
        data: request.toJson(),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        final loginResponse = LoginResponse.fromJson(response.data);
        final token = loginResponse.data.token;
        
        // Save token first
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', token);
        
        // Extract store_id from JWT token
        final storeIdFromToken = JwtHelper.extractStoreId(token);
        
        if (storeIdFromToken != null) {
          await prefs.setString('store_id', storeIdFromToken);
        }
        
        // CRITICAL: Refresh DioClient cache with new token and store_id
        await _dioClient.refreshCache();
        
        return loginResponse;
      } else {
        throw Exception(response.data['message'] ?? 'Login failed');
      }
    } on DioException catch (e) {
      if (e.response != null) {
        throw Exception(e.response?.data['message'] ?? 'Login failed');
      }
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      throw Exception('Login failed: ${e.toString()}');
    }
  }

  Future<UserResponse> getCurrentUser() async {
    try {
      debugPrint('🔍 Fetching current user from /auth/me');
      final response = await _dioClient.dio.get('/auth/me');
      
      if (response.statusCode == 200) {
        final userResponse = UserResponse.fromJson(response.data);
        
        // Update store_id from user data if available
        final prefs = await SharedPreferences.getInstance();
        final storeId = userResponse.data.storeId;
        if (storeId != null && storeId.isNotEmpty && storeId != '00000000-0000-0000-0000-000000000000') {
          await prefs.setString('store_id', storeId);
          
          // Refresh DioClient cache to update store_id in headers
          await _dioClient.refreshCache();
        }
        
        debugPrint('✅ User fetched successfully: ${userResponse.data.name}');
        return userResponse;
      } else {
        final message = response.data is Map ? (response.data['message'] ?? 'Failed to get user data') : 'Failed to get user data';
        debugPrint('❌ Failed to get user: $message (${response.statusCode})');
        throw Exception('$message (${response.statusCode})');
      }
    } on DioException catch (e) {
      debugPrint('❌ DioException in getCurrentUser:');
      debugPrint('   Type: ${e.type}');
      debugPrint('   Message: ${e.message}');
      
      if (e.type == DioExceptionType.connectionTimeout || 
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw Exception('Connection timeout - Please check your network');
      } else if (e.type == DioExceptionType.connectionError) {
        throw Exception('Cannot connect to server - Please check if backend is running');
      } else if (e.response != null) {
        final message = e.response?.data is Map ? (e.response?.data['message'] ?? 'Server error') : 'Server error';
        throw Exception('$message (${e.response?.statusCode})');
      }
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      debugPrint('❌ Unexpected error in getCurrentUser: ${e.toString()}');
      throw Exception('Error: ${e.toString()}');
    }
  }

  Future<void> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('token');
      await prefs.remove('store_id');
      
      // Clear DioClient cache
      _dioClient.clearCache();
    } catch (e) {
      // Even if there's an error, we should still try to clear the session
      // This ensures logout works even without network
    }
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token') != null;
  }
}
