import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';

final sedeRepositoryProvider = Provider<SedeRepository>(
  (ref) => SedeRepository(ref.read(dioProvider)),
);

class SedeRepository {
  const SedeRepository(this._dio);
  final Dio _dio;

  Future<void> registerSedeFromDevice({
    required String userId,
    required double latitude,
    required double longitude,
    required String nombre,
  }) async {
    await _dio.post(
      '/api/locations/register-from-device',
      data: {
        'userId': userId,
        'latitude': latitude,
        'longitude': longitude,
        'nombre': nombre,
      },
    );
  }
}
