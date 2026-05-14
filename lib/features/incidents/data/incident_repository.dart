import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/network/dio_client.dart';
import '../models/incident_model.dart';

final incidentRepositoryProvider = Provider<IncidentRepository>(
  (ref) => IncidentRepository(ref.read(dioProvider)),
);

class IncidentRepository {
  const IncidentRepository(this._dio);
  final Dio _dio;

  Future<List<Incidencia>> getByUser(String userId) async {
    final res = await _dio.get('/api/incidencias/user/$userId');
    return (res.data as List<dynamic>)
        .map((e) => Incidencia.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Incidencia>> getAssigned(String userId) async {
    final res = await _dio.get('/api/incidencias/asignadas/$userId');
    return (res.data as List<dynamic>)
        .map((e) => Incidencia.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Incidencia> getById(String id) async {
    final res = await _dio.get('/api/incidencias/$id');
    return Incidencia.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> create({
    required String userId,
    required DateTime fecha,
    required String ubicacion,
    required String areaAfectada,
    required String tipoIncidente,
    required String gradoSeveridad,
    required String descripcion,
    String? recomendacion,
    List<XFile> imageFiles = const [],
  }) async {
    final form = FormData.fromMap({
      'user': userId,
      'fecha': fecha.toIso8601String(),
      'ubicacion': ubicacion,
      'areaAfectada': areaAfectada,
      'tipoIncidente': tipoIncidente,
      'gradoSeveridad': gradoSeveridad,
      'descripcion': descripcion,
      if (recomendacion != null && recomendacion.isNotEmpty)
        'recomendacion': recomendacion,
    });

    for (final file in imageFiles) {
      form.files.add(MapEntry(
        'imagenes',
        await MultipartFile.fromFile(file.path, filename: file.name),
      ));
    }

    await _dio.post('/api/incidencias', data: form);
  }

  Future<void> update({
    required String id,
    required Map<String, dynamic> data,
    List<XFile> newImageFiles = const [],
    List<String> existingImages = const [],
  }) async {
    final form = FormData();

    data.forEach((key, value) {
      if (value != null) {
        form.fields.add(MapEntry(key, value.toString()));
      }
    });

    if (newImageFiles.isNotEmpty) {
      for (final file in newImageFiles) {
        form.files.add(MapEntry(
          'imagenes',
          await MultipartFile.fromFile(file.path, filename: file.name),
        ));
      }
      if (existingImages.isNotEmpty) {
        form.fields.add(
          MapEntry('existingImages', existingImages.join(',')),
        );
      }
    }

    await _dio.put('/api/incidencias/$id', data: form);
  }

  Future<void> delete(String id) async {
    await _dio.delete('/api/incidencias/$id');
  }

  Future<void> markAsResolved({
    required String id,
    required String userId,
    required String notas,
  }) async {
    await _dio.put('/api/incidencias/$id', data: {
      'estado': 'Resuelto',
      'user': userId,
      'notasEstado': notas,
    });
  }

  Future<void> addResolutionImages({
    required String id,
    required List<XFile> imageFiles,
  }) async {
    final form = FormData();
    for (final file in imageFiles) {
      form.files.add(MapEntry(
        'files',
        await MultipartFile.fromFile(file.path, filename: file.name),
      ));
    }
    await _dio.post('/api/incidencias/$id/resolution-images', data: form);
  }
}
