import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/auth_interceptor.dart';
import '../../../core/storage/secure_storage.dart';
import '../data/auth_repository.dart';
import '../models/auth_models.dart';
import '../../../shared/models/user_model.dart';

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.read(authRepositoryProvider));
});

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._repository) : super(const AuthState.initial()) {
    _authExpiredSub = authExpiredStream.listen((_) => _onSessionExpired());
    _init();
  }

  final AuthRepository _repository;
  late final StreamSubscription<void> _authExpiredSub;

  @override
  void dispose() {
    _authExpiredSub.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final token = await SecureStorage.getAccessToken();
      final userJson = await SecureStorage.getUser();
      if (token != null && userJson != null) {
        final user = User.fromJsonString(userJson);
        state = AuthState(user: user, isAuthenticated: true, isLoading: false);
      } else {
        state = const AuthState(isLoading: false);
      }
    } catch (_) {
      state = const AuthState(isLoading: false);
    }
  }

  Future<({bool success, String? error})> login(
    String email,
    String password,
  ) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final auth = await _repository.login(email, password);
      await _persist(auth);
      state = AuthState(
        user: auth.user,
        isAuthenticated: true,
        isLoading: false,
      );
      return (success: true, error: null);
    } on Exception catch (e) {
      final msg = _parseError(e);
      state = state.copyWith(isLoading: false, error: msg);
      return (success: false, error: msg);
    }
  }

  Future<({bool success, String? error})> loginWithMicrosoft() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final auth = await _repository.microsoftLogin();
      await _persist(auth);
      state = AuthState(
        user: auth.user,
        isAuthenticated: true,
        isLoading: false,
      );
      return (success: true, error: null);
    } on Exception catch (e) {
      final raw = e.toString();
      // User dismissed the browser — no error shown
      if (raw.contains('CANCELED') ||
          raw.contains('cancelled') ||
          raw.contains('cancelado')) {
        state = state.copyWith(isLoading: false);
        return (success: false, error: null);
      }
      final msg = raw.replaceFirst('Exception: ', '');
      state = state.copyWith(isLoading: false, error: msg);
      return (success: false, error: msg);
    }
  }

  Future<void> logout() async {
    try {
      await _repository.logout();
    } catch (_) {}
    await SecureStorage.clearAll();
    state = const AuthState(isLoading: false);
  }

  Future<void> refreshUser(User user) async {
    await SecureStorage.saveUser(user.toJsonString());
    state = state.copyWith(user: user);
  }

  void _onSessionExpired() {
    state = const AuthState(isLoading: false);
  }

  Future<void> _persist(AuthResponse auth) async {
    await SecureStorage.saveTokens(
      accessToken: auth.accessToken,
      refreshToken: auth.refreshToken,
    );
    await SecureStorage.saveUser(auth.user.toJsonString());
  }

  String _parseError(Exception e) {
    final msg = e.toString();
    if (msg.contains('401') || msg.contains('credenciales')) {
      return 'Credenciales inválidas. Verifica tu correo y contraseña.';
    }
    if (msg.contains('SocketException') || msg.contains('network')) {
      return 'Sin conexión a internet. Verifica tu red.';
    }
    return 'Error al iniciar sesión. Intenta de nuevo.';
  }
}
