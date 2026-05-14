import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../models/attendance_model.dart';

final _fastApiDioProvider = Provider<Dio>((ref) {
  return Dio(BaseOptions(
    baseUrl: ApiConstants.fastApiUrl,
    connectTimeout: const Duration(milliseconds: 30000),
    receiveTimeout: const Duration(milliseconds: 30000),
  ));
});

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => AttendanceRepository(
    ref.read(dioProvider),
    ref.read(_fastApiDioProvider),
  ),
);

class AttendanceRepository {
  const AttendanceRepository(this._dio, this._fastApiDio);

  final Dio _dio;
  final Dio _fastApiDio;

  Future<AsistenciaData?> getAsistencia(String userId) async {
    final res = await _dio.get('/api/attendance/user/$userId');
    final raw = res.data;
    if (raw is Map<String, dynamic> && raw['data'] is Map<String, dynamic>) {
      return AsistenciaData.fromJson(raw['data'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<AttendanceMarkResponse> marcar({
    required String userId,
    required String tipo,
    required double latitude,
    required double longitude,
    required XFile photo,
  }) async {
    final form = FormData.fromMap({
      'userId': userId,
      'tipo': tipo,
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
    });
    form.files.add(MapEntry(
      'photo',
      await MultipartFile.fromFile(photo.path, filename: photo.name),
    ));

    final res = await _fastApiDio.post('/api/attendance/marcar', data: form);
    return AttendanceMarkResponse.fromJson(res.data as Map<String, dynamic>);
  }
}
