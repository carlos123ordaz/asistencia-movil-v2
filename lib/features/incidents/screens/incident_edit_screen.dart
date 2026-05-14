import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../data/incident_repository.dart';
import '../models/incident_model.dart';
import '../providers/incident_provider.dart';
import '../../../shared/utils/incident_utils.dart';

class IncidentEditScreen extends ConsumerWidget {
  const IncidentEditScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(incidentDetailProvider(id));
    return state.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Editar reporte')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error: $e')),
      ),
      data: (inc) => _EditBody(incident: inc),
    );
  }
}

class _EditBody extends ConsumerStatefulWidget {
  const _EditBody({required this.incident});
  final Incidencia incident;

  @override
  ConsumerState<_EditBody> createState() => _EditBodyState();
}

class _EditBodyState extends ConsumerState<_EditBody> {
  final _picker = ImagePicker();

  late DateTime _fecha;
  late String _ubicacion;
  late String _areaAfectada;
  late String _tipoIncidente;
  late String _gradoSeveridad;
  late String _descripcion;
  late String _recomendacion;
  late List<String> _existingImages;
  final List<XFile> _newImages = [];
  bool _submitting = false;

  static const _maxImages = 5;

  @override
  void initState() {
    super.initState();
    final inc = widget.incident;
    _fecha = DateTime.tryParse(inc.fecha) ?? DateTime.now();
    _ubicacion = inc.ubicacion;
    _areaAfectada = inc.areaAfectada;
    _tipoIncidente = inc.tipoIncidente;
    _gradoSeveridad = inc.gradoSeveridad;
    _descripcion = inc.descripcion;
    _recomendacion = inc.recomendacion ?? '';
    _existingImages = List.from(inc.imagenes);
  }

  int get _totalImages => _existingImages.length + _newImages.length;

  Future<void> _pickImage(ImageSource source) async {
    if (_totalImages >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Solo puedes agregar hasta $_maxImages imágenes'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final file = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1920,
    );
    if (file != null && mounted) setState(() => _newImages.add(file));
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Cámara'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Galería'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_fecha),
    );
    if (time == null) return;
    setState(() {
      _fecha = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _submit() async {
    if (_tipoIncidente.isEmpty || _ubicacion.isEmpty || _areaAfectada.isEmpty ||
        _gradoSeveridad.isEmpty || _descripcion.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa todos los campos obligatorios (*)'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await ref.read(incidentRepositoryProvider).update(
            id: widget.incident.id,
            data: {
              'fecha': _fecha.toIso8601String(),
              'ubicacion': _ubicacion,
              'areaAfectada': _areaAfectada,
              'tipoIncidente': _tipoIncidente,
              'gradoSeveridad': _gradoSeveridad,
              'descripcion': _descripcion,
              if (_recomendacion.isNotEmpty) 'recomendacion': _recomendacion,
            },
            newImageFiles: _newImages,
            existingImages: _existingImages,
          );
      ref.invalidate(incidentDetailProvider(widget.incident.id));
      await ref.read(incidentListProvider.notifier).load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reporte actualizado exitosamente'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo actualizar la incidencia. Intenta nuevamente.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Editar reporte'),
        backgroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Guardar'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            // Sección 1 — Info básica
            _EditSection(
              icon: Icons.info_outline_rounded,
              title: 'Información Básica',
              children: [
                _EditLabel(label: 'Tipo de incidente', required: true),
                _SelectField(
                  value: _tipoIncidente,
                  placeholder: 'Selecciona el tipo de incidente',
                  options: kTiposIncidente,
                  onSelected: (v) => setState(() => _tipoIncidente = v),
                ),
                const SizedBox(height: 16),
                _EditLabel(label: 'Nivel de severidad', required: true),
                _SeveritySelector(
                  selected: _gradoSeveridad,
                  onSelected: (v) => setState(() => _gradoSeveridad = v),
                ),
                const SizedBox(height: 16),
                _EditLabel(label: 'Área afectada', required: true),
                _SelectField(
                  value: _areaAfectada,
                  placeholder: 'Selecciona el área afectada',
                  options: kAreasAfectadas,
                  onSelected: (v) => setState(() => _areaAfectada = v),
                ),
                const SizedBox(height: 16),
                const _EditLabel(label: 'Fecha y hora', required: true),
                _DateField(value: _fecha, onTap: _pickDateTime),
              ],
            ),

            // Sección 2 — Ubicación
            _EditSection(
              icon: Icons.location_on_outlined,
              title: 'Ubicación',
              children: [
                _EditLabel(label: 'Lugar específico', required: true),
                _EditTextField(
                  initialValue: _ubicacion,
                  placeholder: 'Ej: Oficina 201, Piso 2...',
                  onChanged: (v) => setState(() => _ubicacion = v),
                  maxLines: 2,
                ),
              ],
            ),

            // Sección 3 — Descripción
            _EditSection(
              icon: Icons.description_outlined,
              title: 'Descripción del Incidente',
              children: [
                _EditLabel(label: 'Detalles', required: true),
                _EditTextField(
                  initialValue: _descripcion,
                  placeholder: 'Describe qué ocurrió...',
                  onChanged: (v) => setState(() => _descripcion = v),
                  maxLines: 5,
                ),
                const SizedBox(height: 16),
                const _EditLabel(label: 'Recomendaciones (opcional)'),
                _EditTextField(
                  initialValue: _recomendacion,
                  placeholder: 'Ej: Mejorar la señalización...',
                  onChanged: (v) => setState(() => _recomendacion = v),
                  maxLines: 3,
                ),
              ],
            ),

            // Sección 4 — Imágenes
            _EditSection(
              icon: Icons.photo_library_outlined,
              title: 'Evidencia Fotográfica',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$_totalImages/$_maxImages',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
              children: [
                if (_existingImages.isNotEmpty) ...[
                  const _EditLabel(label: 'Imágenes actuales'),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 120,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _existingImages.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => _ExistingImageCard(
                        url: _existingImages[i],
                        onRemove: () => setState(() => _existingImages.removeAt(i)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_newImages.isNotEmpty) ...[
                  const _EditLabel(label: 'Nuevas imágenes'),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 120,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _newImages.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => _NewImageCard(
                        file: _newImages[i],
                        onRemove: () => setState(() => _newImages.removeAt(i)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                GestureDetector(
                  onTap: _totalImages >= _maxImages ? null : _showImageSourceSheet,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _totalImages >= _maxImages
                            ? const Color(0xFFD1D5DB)
                            : cs.primary,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.add_a_photo_rounded,
                          size: 28,
                          color: _totalImages >= _maxImages
                              ? const Color(0xFFD1D5DB)
                              : cs.primary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _totalImages >= _maxImages
                              ? 'Límite alcanzado'
                              : 'Agregar imagen',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _totalImages >= _maxImages
                                ? const Color(0xFF9CA3AF)
                                : cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _EditSection extends StatelessWidget {
  const _EditSection({
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xFF3B82F6)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              ?trailing,
            ],
          ),
          const Divider(height: 24),
          ...children,
        ],
      ),
    );
  }
}

class _EditLabel extends StatelessWidget {
  const _EditLabel({required this.label, this.required = false});
  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF374151),
          ),
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Colors.red),
              ),
          ],
        ),
      ),
    );
  }
}

class _EditTextField extends StatelessWidget {
  const _EditTextField({
    required this.initialValue,
    required this.placeholder,
    required this.onChanged,
    this.maxLines = 1,
  });
  final String initialValue;
  final String placeholder;
  final ValueChanged<String> onChanged;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: initialValue,
      maxLines: maxLines,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: placeholder,
        hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
        filled: true,
        fillColor: const Color(0xFFF9FAFB),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
      ),
    );
  }
}

class _ExistingImageCard extends StatelessWidget {
  const _ExistingImageCard({required this.url, required this.onRemove});
  final String url;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            url,
            width: 110,
            height: 110,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 110,
              height: 110,
              color: Colors.grey.shade200,
              child: const Icon(Icons.broken_image_rounded, color: Colors.grey),
            ),
          ),
        ),
        Positioned(
          top: -4,
          right: -4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.close_rounded, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

class _NewImageCard extends StatelessWidget {
  const _NewImageCard({required this.file, required this.onRemove});
  final XFile file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            File(file.path),
            width: 110,
            height: 110,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 110,
              height: 110,
              color: Colors.grey.shade200,
              child: const Icon(Icons.image_rounded, color: Colors.grey),
            ),
          ),
        ),
        Positioned(
          top: -4,
          right: -4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.close_rounded, size: 12, color: Colors.white),
            ),
          ),
        ),
        Positioned(
          bottom: 4,
          left: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'Nueva',
              style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Shared form widgets (duplicated to keep file self-contained) ─────────────

class _SelectField extends StatefulWidget {
  const _SelectField({
    required this.value,
    required this.placeholder,
    required this.options,
    required this.onSelected,
  });
  final String value;
  final String placeholder;
  final List<String> options;
  final ValueChanged<String> onSelected;

  @override
  State<_SelectField> createState() => _SelectFieldState();
}

class _SelectFieldState extends State<_SelectField> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.value.isEmpty ? widget.placeholder : widget.value,
                    style: TextStyle(
                      fontSize: 15,
                      color: widget.value.isEmpty
                          ? const Color(0xFF9CA3AF)
                          : const Color(0xFF111827),
                    ),
                  ),
                ),
                const Icon(Icons.expand_more_rounded, color: Color(0xFF9CA3AF)),
              ],
            ),
          ),
        ),
        if (_open)
          Container(
            margin: const EdgeInsets.only(top: 6),
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: widget.options.length,
              itemBuilder: (context, i) {
                final opt = widget.options[i];
                final isSelected = opt == widget.value;
                return ListTile(
                  dense: true,
                  title: Text(opt, style: const TextStyle(fontSize: 14)),
                  trailing: isSelected
                      ? const Icon(Icons.check_rounded, color: Color(0xFF3B82F6))
                      : null,
                  tileColor: isSelected ? const Color(0xFFEFF6FF) : null,
                  onTap: () {
                    widget.onSelected(opt);
                    setState(() => _open = false);
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _SeveritySelector extends StatelessWidget {
  const _SeveritySelector({required this.selected, required this.onSelected});
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Bajo', const Color(0xFF0891B2), const Color(0xFFCFFAFE)),
      ('Medio', const Color(0xFFD97706), const Color(0xFFFEF3C7)),
      ('Alto', const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
      ('Crítico', const Color(0xFF991B1B), const Color(0xFFFEE2E2)),
    ];
    return Row(
      children: items.map((item) {
        final isSelected = selected == item.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelected(item.$1),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isSelected ? item.$3 : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? item.$2 : const Color(0xFFE5E7EB),
                  width: 2,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    getSeveridadIcon(item.$1),
                    size: 20,
                    color: isSelected ? item.$2 : const Color(0xFF9CA3AF),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.$1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? item.$2 : const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.value, required this.onTap});
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined, size: 20, color: Color(0xFF3B82F6)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                formatDateTime(value),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              ),
            ),
            const Icon(Icons.access_time_rounded, size: 20, color: Color(0xFF9CA3AF)),
          ],
        ),
      ),
    );
  }
}
