import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/incident_model.dart';
import '../providers/incident_provider.dart';
import '../../../shared/utils/incident_utils.dart';
import '../../../shared/widgets/status_badge.dart';

class IncidentsScreen extends ConsumerStatefulWidget {
  const IncidentsScreen({super.key});

  @override
  ConsumerState<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends ConsumerState<IncidentsScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _filtroFecha = 'Todas';
  String _filtroEstado = 'Todos';
  String _filtroSeveridad = 'Todos';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _hasFilters =>
      _filtroFecha != 'Todas' ||
      _filtroEstado != 'Todos' ||
      _filtroSeveridad != 'Todos' ||
      _searchQuery.isNotEmpty;

  void _clearFilters() {
    setState(() {
      _filtroFecha = 'Todas';
      _filtroEstado = 'Todos';
      _filtroSeveridad = 'Todos';
      _searchQuery = '';
      _searchCtrl.clear();
    });
  }

  List<MapEntry<String, List<Incidencia>>> _filteredGrouped(List<Incidencia> all) {
    final q = _searchQuery.toLowerCase();
    final now = DateTime.now();

    final filtered = all.where((inc) {
      final matchQ = q.isEmpty ||
          inc.tipoIncidente.toLowerCase().contains(q) ||
          inc.ubicacion.toLowerCase().contains(q) ||
          inc.descripcion.toLowerCase().contains(q) ||
          inc.areaAfectada.toLowerCase().contains(q);

      final matchEstado =
          _filtroEstado == 'Todos' || inc.estado == _filtroEstado;
      final matchSev =
          _filtroSeveridad == 'Todos' || inc.gradoSeveridad == _filtroSeveridad;

      bool matchFecha = true;
      try {
        final dt = DateTime.parse(inc.fecha).toLocal();
        final today = DateTime(now.year, now.month, now.day);
        final yesterday = today.subtract(const Duration(days: 1));
        final d = DateTime(dt.year, dt.month, dt.day);
        if (_filtroFecha == 'Hoy') {
          matchFecha = d == today;
        } else if (_filtroFecha == 'Ayer') {
          matchFecha = d == yesterday;
        } else if (_filtroFecha == 'Semana') {
          matchFecha = dt.isAfter(now.subtract(const Duration(days: 7)));
        } else if (_filtroFecha == 'Mes') {
          matchFecha = dt.isAfter(now.subtract(const Duration(days: 30)));
        }
      } catch (_) {}

      return matchQ && matchEstado && matchSev && matchFecha;
    }).toList()
      ..sort((a, b) {
        try {
          return DateTime.parse(b.fecha).compareTo(DateTime.parse(a.fecha));
        } catch (_) {
          return 0;
        }
      });

    final Map<String, List<Incidencia>> grouped = {};
    for (final inc in filtered) {
      try {
        final dt = DateTime.parse(inc.fecha).toLocal();
        final key = formatRelativeDate(dt);
        grouped.putIfAbsent(key, () => []).add(inc);
      } catch (_) {}
    }
    return grouped.entries.toList();
  }

  void _showFilterSheet(BuildContext context, String type) {
    final options = switch (type) {
      'fecha' => ['Todas', 'Hoy', 'Ayer', 'Esta semana', 'Este mes'],
      'estado' => ['Todos', 'Pendiente', 'En Revisión', 'Resuelto', 'Cerrado'],
      _ => ['Todos', 'Bajo', 'Medio', 'Alto', 'Crítico'],
    };
    final currentValue = switch (type) {
      'fecha' => _filtroFecha,
      'estado' => _filtroEstado,
      _ => _filtroSeveridad,
    };
    final title = switch (type) {
      'fecha' => 'Filtrar por fecha',
      'estado' => 'Filtrar por estado',
      _ => 'Filtrar por severidad',
    };

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...options.map((opt) {
              final rawValue = opt == 'Esta semana' ? 'Semana' : opt == 'Este mes' ? 'Mes' : opt;
              final isSelected = rawValue == currentValue;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(opt),
                trailing: isSelected ? const Icon(Icons.check_rounded, color: Color(0xFF2563EB)) : null,
                tileColor: isSelected ? const Color(0xFFEFF6FF) : null,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                onTap: () {
                  setState(() {
                    if (type == 'fecha') {
                      _filtroFecha = rawValue;
                    } else if (type == 'estado') {
                      _filtroEstado = rawValue;
                    } else {
                      _filtroSeveridad = rawValue;
                    }
                  });
                  Navigator.of(context).pop();
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = ref.watch(incidentListProvider);

    String filterLabel(String type) {
      return switch (type) {
        'fecha' => _filtroFecha == 'Todas' ? 'Fecha' : _filtroFecha,
        'estado' => _filtroEstado == 'Todos' ? 'Estado' : _filtroEstado,
        _ => _filtroSeveridad == 'Todos' ? 'Severidad' : _filtroSeveridad,
      };
    }

    bool filterActive(String type) => switch (type) {
          'fecha' => _filtroFecha != 'Todas',
          'estado' => _filtroEstado != 'Todos',
          _ => _filtroSeveridad != 'Todos',
        };

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Incidencias'),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.assignment_outlined),
            onPressed: () => context.push('/assigned-incidents'),
            tooltip: 'Asignadas',
          ),
        ],
      ),
      body: state.isLoading && state.incidents.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => ref.read(incidentListProvider.notifier).load(),
              child: Builder(builder: (context) {
                final groups = _filteredGrouped(state.incidents);
                final totalResults = groups.fold<int>(0, (t, g) => t + g.value.length);

                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                        child: Text(
                          '$totalResults resultado${totalResults != 1 ? 's' : ''}${_hasFilters ? ' con filtros aplicados' : ''}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),

                    // Search
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: SearchBar(
                          controller: _searchCtrl,
                          hintText: 'Buscar tipo, ubicación, área...',
                          leading: const Icon(Icons.search_rounded),
                          trailing: _searchQuery.isNotEmpty
                              ? [
                                  IconButton(
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => setState(() {
                                      _searchQuery = '';
                                      _searchCtrl.clear();
                                    }),
                                  ),
                                ]
                              : null,
                          onChanged: (v) => setState(() => _searchQuery = v),
                          elevation: const WidgetStatePropertyAll(0),
                          backgroundColor: WidgetStatePropertyAll(Colors.white),
                          side: WidgetStatePropertyAll(
                            BorderSide(color: Colors.grey.shade200),
                          ),
                        ),
                      ),
                    ),

                    // Filter chips
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            for (final type in ['fecha', 'estado', 'severidad'])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(filterLabel(type)),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.expand_more_rounded, size: 16),
                                    ],
                                  ),
                                  selected: filterActive(type),
                                  onSelected: (_) => _showFilterSheet(context, type),
                                  showCheckmark: false,
                                ),
                              ),
                            if (_hasFilters)
                              TextButton.icon(
                                onPressed: _clearFilters,
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: const Text('Limpiar'),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.red,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                        child: Text(
                          'Agrupados por fecha de incidencia',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),

                    // Grouped list
                    if (groups.isEmpty)
                      SliverFillRemaining(
                        child: _EmptyState(hasFilters: _hasFilters),
                      )
                    else
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, i) {
                            final group = groups[i];
                            return _DateGroup(
                              date: group.key,
                              incidents: group.value,
                            );
                          },
                          childCount: groups.length,
                        ),
                      ),

                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                );
              }),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/incident/form'),
        backgroundColor: const Color(0xFF2563EB),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
      ),
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _DateGroup extends StatelessWidget {
  const _DateGroup({required this.date, required this.incidents});
  final String date;
  final List<Incidencia> incidents;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(
              date.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF94A3B8),
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          ...incidents.map((inc) => _IncidentCard(incident: inc)),
        ],
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({required this.incident});
  final Incidencia incident;

  @override
  Widget build(BuildContext context) {
    final estadoStyle = getEstadoStyle(incident.estado);
    final sevStyle = getSeveridadStyle(incident.gradoSeveridad);

    String timeStr = '';
    String dateStr = '';
    try {
      final dt = DateTime.parse(incident.fecha).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      timeStr = '$h:$m';
      dateStr = formatShortDate(incident.fecha);
    } catch (_) {}

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => context.push('/incident/${incident.id}'),
        borderRadius: BorderRadius.circular(16),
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
                      color: estadoStyle.bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      getSeveridadIcon(incident.gradoSeveridad),
                      size: 20,
                      color: estadoStyle.text,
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
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111827),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.business_outlined, size: 13, color: Color(0xFF94A3B8)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                incident.areaAfectada,
                                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF94A3B8)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                incident.ubicacion,
                                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFFCBD5E1)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                incident.descripcion,
                style: const TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      children: [
                        StatusBadge(label: incident.estado, style: estadoStyle),
                        StatusBadge(label: incident.gradoSeveridad, style: sevStyle),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(dateStr, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      Text(timeStr, style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasFilters});
  final bool hasFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Icon(Icons.warning_amber_rounded, size: 32, color: Color(0xFFD1D5DB)),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay incidencias',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              hasFilters
                  ? 'No se encontraron incidencias con los filtros aplicados'
                  : 'Aún no has registrado ninguna incidencia',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF94A3B8)),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
