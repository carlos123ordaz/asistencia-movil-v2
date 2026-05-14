import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/user_model.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.read(dioProvider)),
);

class ProfileRepository {
  const ProfileRepository(this._dio);
  final Dio _dio;

  Future<User> getUser(String userId) async {
    final response = await _dio.get('/api/users/$userId');
    return User.fromJson(response.data as Map<String, dynamic>);
  }

  Future<User> getMyProfile() async {
    final response = await _dio.get('/api/users/me');
    return User.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> savePushToken(String userId, String pushToken) async {
    await _dio.post(
      '/api/users/push-token',
      data: {'userId': userId, 'pushToken': pushToken},
    );
  }
}
