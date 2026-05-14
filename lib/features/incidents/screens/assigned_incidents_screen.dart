import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/incident_model.dart';
import '../providers/incident_provider.dart';
import '../../../shared/utils/incident_utils.dart';
import '../../../shared/widgets/status_badge.dart';

class AssignedIncidentsScreen extends ConsumerStatefulWidget {
  const AssignedIncidentsScreen({super.key});

  @override
  ConsumerState<AssignedIncidentsScreen> createState() =>
      _AssignedIncidentsScreenState();
}

class _AssignedIncidentsScreenState
    extends ConsumerState<AssignedIncidentsScreen> {
  String _search = '';
  String _filterEstado = 'Todos';
  String _filterSeveridad = 'Todos';

  static const _estadoOptions = ['Todos', 'Pendiente', 'En proceso', 'Resuelto'];
  static const _severidadOptions = ['Todos', 'Bajo', 'Medio', 'Alto', 'Crítico'];

  List<Incidencia> _filtered(List<Incidencia> all) {
    return all.where((inc) {
      if (_filterEstado != 'Todos' && inc.estado != _filterEstado) return false;
      if (_filterSeveridad != 'Todos' && inc.gradoSeveridad != _filterSeveridad) {
        return false;
      }
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        if (!inc.tipoIncidente.toLowerCase().contains(q) &&
            !inc.ubicacion.toLowerCase().contains(q) &&
            !(inc.user?.fullName.toLowerCase().contains(q) ?? false)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setModal) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filtros',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _filterEstado = 'Todos';
                        _filterSeveridad = 'Todos';
                      });
                      Navigator.pop(context);
                    },
                    child: const Text('Limpiar'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Estado',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _estadoOptions.map((o) {
                  final sel = _filterEstado == o;
                  return ChoiceChip(
                    label: Text(o),
                    selected: sel,
                    onSelected: (_) => setModal(() {
                      setState(() => _filterEstado = o);
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'Severidad',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _severidadOptions.map((o) {
                  final sel = _filterSeveridad == o;
                  return ChoiceChip(
                    label: Text(o),
                    selected: sel,
                    onSelected: (_) => setModal(() {
                      setState(() => _filterSeveridad = o);
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Aplicar filtros'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listState = ref.watch(assignedIncidentListProvider);
    final incidents = listState.incidents;
    final filtered = _filtered(incidents);

    final hasFilters = _filterEstado != 'Todos' || _filterSeveridad != 'Todos';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Asignadas a mí'),
            if (incidents.isNotEmpty)
              Text(
                '${incidents.length} incidencia${incidents.length != 1 ? 's' : ''}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Color(0xFF64748B)),
              ),
          ],
        ),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () => ref.read(assignedIncidentListProvider.notifier).load(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search + filter bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: InputDecoration(
                      hintText: 'Buscar por tipo, ubicación...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      hintStyle: const TextStyle(fontSize: 14),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: hasFilters,
                  child: IconButton(
                    onPressed: _showFilterSheet,
                    icon: const Icon(Icons.tune_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: hasFilters
                          ? Theme.of(context).colorScheme.primaryContainer
                          : const Color(0xFFF8FAFC),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filter chips row
          if (_filterEstado != 'Todos' || _filterSeveridad != 'Todos')
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  if (_filterEstado != 'Todos')
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text(_filterEstado),
                        onDeleted: () => setState(() => _filterEstado = 'Todos'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  if (_filterSeveridad != 'Todos')
                    InputChip(
                      label: Text(_filterSeveridad),
                      onDeleted: () => setState(() => _filterSeveridad = 'Todos'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),

          // List
          Expanded(
            child: listState.isLoading && incidents.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : listState.error != null && incidents.isEmpty
                    ? _ErrorState(
                        message: listState.error!,
                        onRetry: () =>
                            ref.read(assignedIncidentListProvider.notifier).load(),
                      )
                    : filtered.isEmpty
                        ? _EmptyState(
                            hasFilters: hasFilters || _search.isNotEmpty,
                            onClear: () => setState(() {
                              _search = '';
                              _filterEstado = 'Todos';
                              _filterSeveridad = 'Todos';
                            }),
                          )
                        : RefreshIndicator(
                            onRefresh: () =>
                                ref.read(assignedIncidentListProvider.notifier).load(),
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (context, i) => _AssignedCard(
                                incident: filtered[i],
                                onTap: () => context.push(
                                  '/assigned-incidents/${filtered[i].id}',
                                ),
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

// ─── Cards & states ───────────────────────────────────────────────────────────

class _AssignedCard extends StatelessWidget {
  const _AssignedCard({required this.incident, required this.onTap});
  final Incidencia incident;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sevStyle = getSeveridadStyle(incident.gradoSeveridad);
    final estStyle = getEstadoStyle(incident.estado);
    final isOverdueFlag = isOverdue(incident.deadline, incident.estado);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isOverdueFlag
                  ? Colors.red.withValues(alpha: 0.4)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: sevStyle.bg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        getSeveridadIcon(incident.gradoSeveridad),
                        color: sevStyle.text,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            incident.tipoIncidente,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            incident.ubicacion,
                            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 20),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    StatusBadge(label: incident.gradoSeveridad, style: sevStyle),
                    const SizedBox(width: 6),
                    StatusBadge(label: incident.estado, style: estStyle),
                    const Spacer(),
                    if (incident.deadline != null)
                      Row(
                        children: [
                          Icon(
                            Icons.event_rounded,
                            size: 13,
                            color: isOverdueFlag ? Colors.red : const Color(0xFF64748B),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            formatShortDate(incident.deadline!),
                            style: TextStyle(
                              fontSize: 12,
                              color: isOverdueFlag ? Colors.red : const Color(0xFF64748B),
                              fontWeight: isOverdueFlag ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, size: 13, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Reportado por: ${incident.user?.fullName ?? 'Desconocido'}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.access_time_rounded, size: 13, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 4),
                    Text(
                      formatRelativeDate(DateTime.tryParse(incident.fecha) ?? DateTime.now()),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasFilters, required this.onClear});
  final bool hasFilters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.assignment_turned_in_outlined, size: 64, color: Color(0xFFCBD5E1)),
          const SizedBox(height: 16),
          Text(
            hasFilters
                ? 'Sin resultados con los filtros actuales'
                : 'No tienes incidencias asignadas',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
            textAlign: TextAlign.center,
          ),
          if (hasFilters) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onClear, child: const Text('Limpiar filtros')),
          ],
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 56, color: Color(0xFFCBD5E1)),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF475569)),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
