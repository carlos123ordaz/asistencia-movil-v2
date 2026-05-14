import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../data/incident_repository.dart';
import '../models/incident_model.dart';
import '../providers/incident_provider.dart';
import '../../../shared/utils/incident_utils.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/image_gallery_viewer.dart';
import '../../auth/providers/auth_provider.dart';

class AssignedIncidentDetailScreen extends ConsumerWidget {
  const AssignedIncidentDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(incidentDetailProvider(id));
    return state.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Detalle')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error: $e')),
      ),
      data: (inc) => _AssignedDetailBody(incident: inc, incidentId: id),
    );
  }
}

class _AssignedDetailBody extends ConsumerStatefulWidget {
  const _AssignedDetailBody({required this.incident, required this.incidentId});
  final Incidencia incident;
  final String incidentId;

  @override
  ConsumerState<_AssignedDetailBody> createState() => _AssignedDetailBodyState();
}

class _AssignedDetailBodyState extends ConsumerState<_AssignedDetailBody> {
  bool _resolving = false;

  Future<void> _showResolveModal() async {
    final notesCtrl = TextEditingController();
    final picker = ImagePicker();
    final List<XFile> photos = [];
    bool uploading = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Marcar como resuelto',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Describe cómo se resolvió el incidente',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: notesCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Notas de resolución (obligatorio)...',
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
              const SizedBox(height: 16),

              // Resolution photos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Fotos de resolución (${photos.length}/3)',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  if (photos.length < 3)
                    TextButton.icon(
                      onPressed: () async {
                        final file = await picker.pickImage(
                          source: ImageSource.camera,
                          imageQuality: 85,
                        );
                        if (file != null) setModal(() => photos.add(file));
                      },
                      icon: const Icon(Icons.camera_alt_rounded, size: 18),
                      label: const Text('Foto'),
                    ),
                ],
              ),
              if (photos.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 80,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) => Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(photos[i].path),
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: -4,
                          right: -4,
                          child: GestureDetector(
                            onTap: () => setModal(() => photos.removeAt(i)),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(Icons.close_rounded, size: 11, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          if (notesCtrl.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Las notas de resolución son obligatorias'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            return;
                          }
                          setModal(() => uploading = true);
                          Navigator.pop(ctx);
                          await _resolveIncident(
                            notes: notesCtrl.text.trim(),
                            photos: photos,
                          );
                        },
                  icon: uploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_rounded),
                  label: Text(uploading ? 'Procesando...' : 'Confirmar resolución'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _resolveIncident({
    required String notes,
    required List<XFile> photos,
  }) async {
    if (!mounted) return;
    setState(() => _resolving = true);
    try {
      final userId = ref.read(authNotifierProvider).user?.id ?? '';
      await ref.read(incidentRepositoryProvider).markAsResolved(
            id: widget.incidentId,
            userId: userId,
            notas: notes,
          );
      if (photos.isNotEmpty) {
        await ref.read(incidentRepositoryProvider).addResolutionImages(
              id: widget.incidentId,
              imageFiles: photos,
            );
      }
      ref.invalidate(incidentDetailProvider(widget.incidentId));
      ref.read(assignedIncidentListProvider.notifier).load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Incidencia marcada como resuelta'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo actualizar el estado. Intenta nuevamente.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inc = widget.incident;
    final sevStyle = getSeveridadStyle(inc.gradoSeveridad);
    final estStyle = getEstadoStyle(inc.estado);
    final canResolve = inc.estado == 'Pendiente' || inc.estado == 'En proceso';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Asignada'),
        backgroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    inc.tipoIncidente,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 14, color: Color(0xFF64748B)),
                      const SizedBox(width: 5),
                      Text(
                        formatDateTimeFromIso(inc.fecha),
                        style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      StatusBadge(label: inc.gradoSeveridad, style: sevStyle),
                      StatusBadge(label: inc.estado, style: estStyle),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Info
            _Card(
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    label: 'Ubicación',
                    value: inc.ubicacion,
                  ),
                  _InfoRow(
                    icon: Icons.business_outlined,
                    label: 'Área afectada',
                    value: inc.areaAfectada,
                  ),
                  _InfoRow(
                    icon: Icons.person_outline_rounded,
                    label: 'Reportado por',
                    value: inc.user?.fullName ?? 'Desconocido',
                  ),
                  if (inc.deadline != null)
                    _InfoRow(
                      icon: Icons.event_outlined,
                      label: 'Fecha límite',
                      value: formatFullDate(inc.deadline!),
                      alert: isOverdue(inc.deadline, inc.estado),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Description
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Descripción',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    inc.descripcion,
                    style: const TextStyle(fontSize: 14, color: Color(0xFF334155), height: 1.6),
                  ),
                ],
              ),
            ),

            if (inc.recomendacion != null && inc.recomendacion!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recomendación',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      inc.recomendacion!,
                      style: const TextStyle(fontSize: 14, color: Color(0xFF475569), height: 1.6),
                    ),
                  ],
                ),
              ),
            ],

            if (inc.imagenes.isNotEmpty) ...[
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Evidencias',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    HorizontalImageStrip(images: inc.imagenes, title: 'Evidencias'),
                  ],
                ),
              ),
            ],

            if (inc.historialEstados.length > 1) ...[
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Historial',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    ...inc.historialEstados.reversed.toList().asMap().entries.map(
                          (entry) => _HistoryItem(
                            item: entry.value,
                            isLast: entry.key == inc.historialEstados.length - 1,
                          ),
                        ),
                  ],
                ),
              ),
            ],

            if (canResolve) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _resolving ? null : _showResolveModal,
                  icon: _resolving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded),
                  label: Text(_resolving ? 'Procesando...' : 'Marcar como resuelto'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.alert = false,
  });
  final IconData icon;
  final String label;
  final String value;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: alert ? Colors.red : const Color(0xFF64748B)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: alert ? Colors.red : const Color(0xFF0F172A),
              ),
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryItem extends StatelessWidget {
  const _HistoryItem({required this.item, required this.isLast});
  final HistorialEstado item;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    String dateStr = '';
    try {
      final dt = DateTime.parse(item.fecha).toLocal();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final h = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      dateStr = '$d/$m/${dt.year.toString().substring(2)} $h:$min';
    } catch (_) {}

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 14,
            child: Column(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 5),
                  decoration: const BoxDecoration(
                    color: Color(0xFF3B82F6),
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 1,
                    height: 40,
                    color: const Color(0xFFDBEAFE),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.estado,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Text(
                      dateStr,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
                if (item.usuario != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.usuario!.fullName,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  ),
                ],
                if (item.notas != null && item.notas!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.notas!,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
