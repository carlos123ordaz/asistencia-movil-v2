import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/profile_repository.dart';
import '../data/sede_repository.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/providers/auth_provider.dart';

// State for change-password form
class PasswordChangeState {
  final bool isLoading;
  final String? error;
  final bool success;

  const PasswordChangeState({
    this.isLoading = false,
    this.error,
    this.success = false,
  });

  PasswordChangeState copyWith({
    bool? isLoading,
    String? error,
    bool? success,
    bool clearError = false,
  }) =>
      PasswordChangeState(
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
        success: success ?? this.success,
      );
}

final passwordChangeProvider =
    StateNotifierProvider.autoDispose<PasswordChangeNotifier, PasswordChangeState>(
  (ref) => PasswordChangeNotifier(ref),
);

class PasswordChangeNotifier extends StateNotifier<PasswordChangeState> {
  PasswordChangeNotifier(this._ref) : super(const PasswordChangeState());
  final Ref _ref;

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _ref.read(authNotifierProvider).user;
    if (user == null) return false;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _ref.read(authRepositoryProvider).changePassword(
            userId: user.id,
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      state = state.copyWith(isLoading: false, success: true);
      return true;
    } catch (e) {
      final msg = e.toString().contains('contraseña')
          ? 'La contraseña actual es incorrecta.'
          : 'Error al cambiar la contraseña.';
      state = state.copyWith(isLoading: false, error: msg);
      return false;
    }
  }
}

// Sede registration
class SedeRegistrationState {
  final bool isLoading;
  final String? error;
  final bool success;

  const SedeRegistrationState({
    this.isLoading = false,
    this.error,
    this.success = false,
  });

  SedeRegistrationState copyWith({
    bool? isLoading,
    String? error,
    bool? success,
    bool clearError = false,
  }) =>
      SedeRegistrationState(
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
        success: success ?? this.success,
      );
}

final sedeRegistrationProvider = StateNotifierProvider.autoDispose<
    SedeRegistrationNotifier, SedeRegistrationState>(
  (ref) => SedeRegistrationNotifier(ref),
);

class SedeRegistrationNotifier extends StateNotifier<SedeRegistrationState> {
  SedeRegistrationNotifier(this._ref) : super(const SedeRegistrationState());
  final Ref _ref;

  Future<bool> registerSede({
    required double latitude,
    required double longitude,
    required String nombre,
  }) async {
    final user = _ref.read(authNotifierProvider).user;
    if (user == null) return false;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _ref.read(sedeRepositoryProvider).registerSedeFromDevice(
            userId: user.id,
            latitude: latitude,
            longitude: longitude,
            nombre: nombre,
          );

      // Refresh user data
      final updatedUser =
          await _ref.read(profileRepositoryProvider).getUser(user.id);
      await _ref.read(authNotifierProvider.notifier).refreshUser(updatedUser);

      state = state.copyWith(isLoading: false, success: true);
      return true;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error al registrar la sede. Intenta de nuevo.',
      );
      return false;
    }
  }
}
