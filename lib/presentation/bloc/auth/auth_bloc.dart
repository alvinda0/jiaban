import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/login/login_request.dart';
import '../../../data/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;

  AuthBloc(this._authRepository) : super(AuthInitial()) {
    on<LoginRequested>(_onLoginRequested);
    on<LogoutRequested>(_onLogoutRequested);
    on<TokenExpired>(_onTokenExpired);
    on<CheckAuthStatus>(_onCheckAuthStatus);
  }

  Future<void> _onLoginRequested(
    LoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final response = await _authRepository.login(
        LoginRequest(
          email: event.email,
          password: event.password,
        ),
      );
      // Wait a bit to ensure token is saved
      await Future.delayed(const Duration(milliseconds: 200));
      emit(AuthAuthenticated(response.data.token));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onLogoutRequested(
    LogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.logout();
    } catch (e) {
      // Even if logout fails, we should still set state to unauthenticated
      // This ensures logout works offline
      print('Logout error (but continuing): $e');
    }
    emit(AuthUnauthenticated());
  }

  Future<void> _onTokenExpired(
    TokenExpired event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.logout();
    } catch (e) {
      // Even if logout fails, we should still set state to unauthenticated
      print('Token expired cleanup error (but continuing): $e');
    }
    emit(AuthUnauthenticated());
  }

  Future<void> _onCheckAuthStatus(
    CheckAuthStatus event,
    Emitter<AuthState> emit,
  ) async {
    try {
      final isLoggedIn = await _authRepository.isLoggedIn();
      if (isLoggedIn) {
        // Verify token is still valid by calling /auth/me
        try {
          debugPrint('🔐 Validating token with backend...');
          await _authRepository.getCurrentUser();
          debugPrint('✅ Token is valid, user authenticated');
          emit(const AuthAuthenticated(''));
        } catch (e) {
          // Token is invalid or expired, clear it
          debugPrint('🚨 Token validation failed: $e');
          debugPrint('🔄 Clearing session and redirecting to login...');
          await _authRepository.logout();
          emit(AuthUnauthenticated());
        }
      } else {
        debugPrint('ℹ️ No token found, user not authenticated');
        emit(AuthUnauthenticated());
      }
    } catch (e) {
      debugPrint('❌ Error in CheckAuthStatus: $e');
      emit(AuthUnauthenticated());
    }
  }
}
