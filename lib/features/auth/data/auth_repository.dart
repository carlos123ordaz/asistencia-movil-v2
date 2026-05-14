import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/user_model.dart';
import '../models/auth_models.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.read(dioProvider)),
);

class AuthRepository {
  const AuthRepository(this._dio);
  final Dio _dio;

  Future<AuthResponse> login(String email, String password) async {
    final response = await _dio.post(
      '/api/auth/login',
      data: {'email': email, 'password': password},
    );
    return AuthResponse.fromJson(response.data as Map<String, dynamic>);
  }

  Future<AuthResponse> microsoftLogin() async {
    // Scheme único para esta app — evita el "Abrir con" cuando la app Expo
    // de Corsusa también tiene registrado el scheme "corsusa".
    const redirectUri = 'corsusaapp://auth/callback';
    final authUrl =
        '${ApiConstants.baseUrl}/api/auth/microsoft/login'
        '?platform=mobile'
        '&redirectUri=${Uri.encodeComponent(redirectUri)}';

    final callbackUrl = await FlutterWebAuth2.authenticate(
      url: authUrl,
      callbackUrlScheme: 'corsusaapp',
    );

    final uri = Uri.parse(callbackUrl);

    final error = uri.queryParameters['error'];
    if (error != null) {
      const errorMessages = {
        'no_code': 'No se recibió código de autorización.',
        'inactive': 'Usuario inactivo. Contacta al administrador.',
        'microsoft_auth_failed': 'Error al autenticar con Microsoft.',
      };
      throw Exception(
        errorMessages[error] ?? 'Error al autenticar con Microsoft.',
      );
    }

    final token = uri.queryParameters['token'];
    final refresh = uri.queryParameters['refresh'];
    final userParam = uri.queryParameters['user'];

    if (token == null || refresh == null || userParam == null) {
      throw Exception('Respuesta inválida del servidor.');
    }

    return AuthResponse(
      accessToken: token,
      refreshToken: refresh,
      user: User.fromJsonString(userParam),
    );
  }

  Future<void> logout() async {
    try {
      await _dio.post('/api/auth/logout');
    } catch (_) {
      // Ignore logout API errors — clear local state regardless
    }
  }

  Future<void> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    await _dio.post(
      '/api/auth/change-password',
      data: {
        'userId': userId,
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }
}
