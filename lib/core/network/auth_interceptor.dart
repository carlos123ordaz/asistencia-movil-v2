import 'dart:async';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../storage/secure_storage.dart';

// Broadcast stream used to signal auth expiry from anywhere in the app.
final _authExpiredController = StreamController<void>.broadcast();
Stream<void> get authExpiredStream => _authExpiredController.stream;

class AuthInterceptor extends Interceptor {
  bool _isRefreshing = false;
  final _pendingRequests = <({RequestOptions options, ErrorInterceptorHandler handler})>[];

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await SecureStorage.getAccessToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode != 401 ||
        err.requestOptions.extra['_retry'] == true) {
      handler.next(err);
      return;
    }

    if (_isRefreshing) {
      _pendingRequests.add((options: err.requestOptions, handler: handler));
      return;
    }

    _isRefreshing = true;

    try {
      final refreshToken = await SecureStorage.getRefreshToken();
      if (refreshToken == null) throw Exception('No refresh token');

      final refreshDio = Dio(BaseOptions(baseUrl: ApiConstants.baseUrl));
      final response = await refreshDio.post(
        '/api/auth/refresh',
        data: {'refreshToken': refreshToken},
      );

      final newAccessToken = response.data['accessToken'] as String;
      await SecureStorage.saveTokens(
        accessToken: newAccessToken,
        refreshToken: refreshToken,
      );

      // Retry original request
      err.requestOptions.extra['_retry'] = true;
      err.requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';

      // Retry all queued requests first
      for (final pending in _pendingRequests) {
        pending.options.headers['Authorization'] = 'Bearer $newAccessToken';
        pending.options.extra['_retry'] = true;
        try {
          final retryDio = Dio(BaseOptions(baseUrl: ApiConstants.baseUrl));
          final r = await retryDio.fetch(pending.options);
          pending.handler.resolve(r);
        } catch (e) {
          pending.handler.next(DioException(requestOptions: pending.options));
        }
      }
      _pendingRequests.clear();

      final retryDio = Dio(BaseOptions(baseUrl: ApiConstants.baseUrl));
      final retryResponse = await retryDio.fetch(err.requestOptions);
      handler.resolve(retryResponse);
    } catch (_) {
      await SecureStorage.clearAll();
      _authExpiredController.add(null);
      for (final pending in _pendingRequests) {
        pending.handler.next(DioException(requestOptions: pending.options));
      }
      _pendingRequests.clear();
      handler.next(err);
    } finally {
      _isRefreshing = false;
    }
  }
}
