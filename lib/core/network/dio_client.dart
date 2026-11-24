import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_constants.dart';
import '../utils/jwt_helper.dart';
import '../utils/navigation_service.dart';
import '../../presentation/bloc/auth/auth_bloc.dart';
import '../../presentation/bloc/auth/auth_event.dart';

class DioClient {
  late final Dio _dio;
  String? _cachedToken;
  String? _cachedStoreId;

  DioClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        validateStatus: (status) => status! < 500,
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Cache token and storeId to avoid repeated SharedPreferences reads
          if (_cachedToken == null || _cachedStoreId == null) {
            final prefs = await SharedPreferences.getInstance();
            _cachedToken = prefs.getString('token');
            _cachedStoreId = prefs.getString('store_id');
            
            // If store_id not in storage, try to extract from token
            if ((_cachedStoreId == null || _cachedStoreId!.isEmpty) && 
                _cachedToken != null && _cachedToken!.isNotEmpty) {
              _cachedStoreId = JwtHelper.extractStoreId(_cachedToken!);
              if (_cachedStoreId != null) {
                await prefs.setString('store_id', _cachedStoreId!);
              }
            }
          }
          
          final isLoginEndpoint = options.path.contains('/auth/login');
          
          // Add Authorization header for all authenticated requests
          if (_cachedToken != null && _cachedToken!.isNotEmpty && !isLoginEndpoint) {
            options.headers['Authorization'] = 'Bearer $_cachedToken';
          }
          
          // Add X-Store-ID header for all endpoints except login
          if (_cachedStoreId != null && _cachedStoreId!.isNotEmpty && !isLoginEndpoint) {
            options.headers['X-Store-ID'] = _cachedStoreId;
          }
          
          // Minimal debug logging (only in debug mode)
          debugPrint('📤 ${options.method} ${options.path}');
          
          return handler.next(options);
        },
        onResponse: (response, handler) {
          debugPrint('✅ ${response.statusCode} ${response.requestOptions.path}');
          return handler.next(response);
        },
        onError: (error, handler) async {
          // Better error logging
          if (error.type == DioExceptionType.connectionTimeout || 
              error.type == DioExceptionType.sendTimeout ||
              error.type == DioExceptionType.receiveTimeout) {
            debugPrint('❌ TIMEOUT ${error.requestOptions.path} - ${error.message}');
          } else if (error.type == DioExceptionType.connectionError) {
            debugPrint('❌ CONNECTION ERROR ${error.requestOptions.path} - ${error.message}');
          } else {
            debugPrint('❌ ${error.response?.statusCode} ${error.requestOptions.path}');
          }
          
          // Handle 400 error for missing X-Store-ID
          if (error.response?.statusCode == 400) {
            final responseData = error.response?.data;
            if (responseData is Map) {
              final message = responseData['message']?.toString() ?? '';
              if (message.contains('X-Store-ID') || 
                  message.contains('store_id') || 
                  message.contains('Store ID')) {
                final prefs = await SharedPreferences.getInstance();
                final token = prefs.getString('token');
                if (token != null) {
                  final storeId = JwtHelper.extractStoreId(token);
                  if (storeId != null) {
                    await prefs.setString('store_id', storeId);
                    _cachedStoreId = storeId; // Update cache
                  }
                }
              }
            }
          }
          
          // Handle 401 Unauthorized - Token expired or invalid
          if (error.response?.statusCode == 401) {
            debugPrint('🚨 Token expired - Auto logout');
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove('token');
            await prefs.remove('store_id');
            _cachedToken = null; // Clear cache
            _cachedStoreId = null; // Clear cache
            
            // Trigger auto logout via AuthBloc
            final context = NavigationService.context;
            if (context != null && context.mounted) {
              context.read<AuthBloc>().add(TokenExpired());
              
              // Show snackbar notification
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Sesi Anda telah berakhir. Silakan login kembali.'),
                  backgroundColor: Colors.orange,
                  duration: Duration(seconds: 3),
                ),
              );
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  Dio get dio => _dio;
  
  // Method to refresh cache after login
  Future<void> refreshCache() async {
    final prefs = await SharedPreferences.getInstance();
    _cachedToken = prefs.getString('token');
    _cachedStoreId = prefs.getString('store_id');
    debugPrint('🔄 Cache refreshed - Token: ${_cachedToken != null}, StoreId: $_cachedStoreId');
  }
  
  // Method to clear cache when user logs out
  void clearCache() {
    _cachedToken = null;
    _cachedStoreId = null;
    debugPrint('🗑️ Cache cleared');
  }
}
