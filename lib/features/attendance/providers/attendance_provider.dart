import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/attendance_repository.dart';
import '../models/attendance_model.dart';
import '../../auth/providers/auth_provider.dart';

class AttendanceState {
  final AsistenciaData? asistencia;
  final bool isLoading;
  final String? error;

  const AttendanceState({
    this.asistencia,
    this.isLoading = false,
    this.error,
  });

  AttendanceState copyWith({
    AsistenciaData? asistencia,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) =>
      AttendanceState(
        asistencia: asistencia ?? this.asistencia,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
      );
}

final attendanceProvider =
    StateNotifierProvider.autoDispose<AttendanceNotifier, AttendanceState>(
  (ref) => AttendanceNotifier(ref),
);

class AttendanceNotifier extends StateNotifier<AttendanceState> {
  AttendanceNotifier(this._ref) : super(const AttendanceState()) {
    final userId = _ref.read(authNotifierProvider).user?.id;
    if (userId != null) load(userId);
  }

  final Ref _ref;

  Future<void> load(String userId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final data =
          await _ref.read(attendanceRepositoryProvider).getAsistencia(userId);
      // Reemplazar estado completo para que data=null limpie la asistencia previa
      state = AttendanceState(asistencia: data, isLoading: false);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'No se pudo cargar la asistencia de hoy',
      );
    }
  }
}
