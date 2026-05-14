import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/incident_repository.dart';
import '../models/incident_model.dart';
import '../../auth/providers/auth_provider.dart';

// ─── List provider ────────────────────────────────────────────────────────────

class IncidentListState {
  final List<Incidencia> incidents;
  final bool isLoading;
  final String? error;

  const IncidentListState({
    this.incidents = const [],
    this.isLoading = false,
    this.error,
  });

  IncidentListState copyWith({
    List<Incidencia>? incidents,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) =>
      IncidentListState(
        incidents: incidents ?? this.incidents,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
      );
}

final incidentListProvider =
    StateNotifierProvider<IncidentListNotifier, IncidentListState>((ref) {
  return IncidentListNotifier(ref);
});

class IncidentListNotifier extends StateNotifier<IncidentListState> {
  IncidentListNotifier(this._ref) : super(const IncidentListState()) {
    load();
  }

  final Ref _ref;

  Future<void> load() async {
    final userId = _ref.read(authNotifierProvider).user?.id;
    if (userId == null) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final data = await _ref.read(incidentRepositoryProvider).getByUser(userId);
      state = state.copyWith(incidents: data, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'No se pudo cargar el historial de incidencias.',
      );
    }
  }

  void removeLocal(String id) {
    state = state.copyWith(
      incidents: state.incidents.where((i) => i.id != id).toList(),
    );
  }
}

// ─── Assigned list provider ───────────────────────────────────────────────────

final assignedIncidentListProvider =
    StateNotifierProvider.autoDispose<AssignedIncidentListNotifier, IncidentListState>(
  (ref) => AssignedIncidentListNotifier(ref),
);

class AssignedIncidentListNotifier extends StateNotifier<IncidentListState> {
  AssignedIncidentListNotifier(this._ref) : super(const IncidentListState()) {
    load();
  }

  final Ref _ref;

  Future<void> load() async {
    final userId = _ref.read(authNotifierProvider).user?.id;
    if (userId == null) return;
    state = state.copyWith(isLoading: true);
    try {
      final data = await _ref.read(incidentRepositoryProvider).getAssigned(userId);
      state = state.copyWith(incidents: data, isLoading: false);
    } catch (_) {
      state = state.copyWith(isLoading: false, error: 'Error al cargar asignadas.');
    }
  }
}

// ─── Assigned count badge provider ───────────────────────────────────────────

final assignedInReviewCountProvider = Provider<int>((ref) {
  ref.watch(incidentListProvider);
  return 0;
});

// ─── Single incident detail ───────────────────────────────────────────────────

final incidentDetailProvider = StateNotifierProvider.autoDispose
    .family<IncidentDetailNotifier, AsyncValue<Incidencia>, String>(
  (ref, id) => IncidentDetailNotifier(ref, id),
);

class IncidentDetailNotifier
    extends StateNotifier<AsyncValue<Incidencia>> {
  IncidentDetailNotifier(this._ref, this._id) : super(const AsyncLoading()) {
    load();
  }

  final Ref _ref;
  final String _id;

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final data = await _ref.read(incidentRepositoryProvider).getById(_id);
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}
