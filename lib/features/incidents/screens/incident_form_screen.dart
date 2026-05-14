import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/incident_repository.dart';
import '../models/incident_model.dart';
import '../providers/incident_provider.dart';

// ─── Main Screen ──────────────────────────────────────────────────────────────

class IncidentFormScreen extends ConsumerStatefulWidget {
  const IncidentFormScreen({super.key});

  @override
  ConsumerState<IncidentFormScreen> createState() => _IncidentFormScreenState();
}

class _IncidentFormScreenState extends ConsumerState<IncidentFormScreen> {
  final _pageController = PageController();
  int _currentStep = 0;
  bool _isSubmitting = false;

  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();

  String? _tipoIncidente;
  String? _gradoSeveridad;
  String? _areaAfectada;
  final _ubicacionCtrl = TextEditingController();
  DateTime _fecha = DateTime.now();
  final _descripcionCtrl = TextEditingController();
  final _recomendacionCtrl = TextEditingController();
  List<XFile> _imageFiles = [];

  static const _stepLabels = ['Tipo', 'Ubicación', 'Descripción', 'Evidencia'];

  @override
  void dispose() {
    _pageController.dispose();
    _ubicacionCtrl.dispose();
    _descripcionCtrl.dispose();
    _recomendacionCtrl.dispose();
    super.dispose();
  }

  bool _validateCurrentStep() {
    switch (_currentStep) {
      case 0:
        if (_tipoIncidente == null || _gradoSeveridad == null) {
          _showError('Selecciona el tipo de incidente y el nivel de severidad.');
          return false;
        }
        return true;
      case 1:
        return _step1Key.currentState?.validate() ?? false;
      case 2:
        return _step2Key.currentState?.validate() ?? false;
      default:
        return true;
    }
  }

  void _goToStep(int step) {
    setState(() => _currentStep = step);
    _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
  }

  void _next() {
    if (!_validateCurrentStep()) return;
    if (_currentStep < _stepLabels.length - 1) _goToStep(_currentStep + 1);
  }

  void _back() {
    if (_currentStep > 0) _goToStep(_currentStep - 1);
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_imageFiles.length >= 5) return;
    final file = await ImagePicker().pickImage(source: source, imageQuality: 80);
    if (file != null) setState(() => _imageFiles.add(file));
  }

  Future<void> _pickDate() async {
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
    if (_imageFiles.isEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sin evidencia fotográfica'),
          content: const Text(
              'No has adjuntado imágenes. ¿Deseas continuar de todas formas?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Continuar')),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    final userId = ref.read(authNotifierProvider).user?.id;
    if (userId == null) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(incidentRepositoryProvider).create(
            userId: userId,
            fecha: _fecha,
            ubicacion: _ubicacionCtrl.text.trim(),
            areaAfectada: _areaAfectada!,
            tipoIncidente: _tipoIncidente!,
            gradoSeveridad: _gradoSeveridad!,
            descripcion: _descripcionCtrl.text.trim(),
            recomendacion: _recomendacionCtrl.text.trim().isEmpty
                ? null
                : _recomendacionCtrl.text.trim(),
            imageFiles: _imageFiles,
          );
      ref.read(incidentListProvider.notifier).load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Incidencia registrada correctamente'),
            backgroundColor: Color(0xFF065F46),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al guardar: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registrar Incidencia'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          _StepTabBar(currentStep: _currentStep, labels: _stepLabels),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _Step1Tipo(
                  tipoIncidente: _tipoIncidente,
                  gradoSeveridad: _gradoSeveridad,
                  onTipoChanged: (v) => setState(() => _tipoIncidente = v),
                  onGradoChanged: (v) => setState(() => _gradoSeveridad = v),
                ),
                _Step2Ubicacion(
                  formKey: _step1Key,
                  areaAfectada: _areaAfectada,
                  ubicacionCtrl: _ubicacionCtrl,
                  fecha: _fecha,
                  onAreaChanged: (v) => setState(() => _areaAfectada = v),
                  onPickDate: _pickDate,
                ),
                _Step3Descripcion(
                  formKey: _step2Key,
                  descripcionCtrl: _descripcionCtrl,
                  recomendacionCtrl: _recomendacionCtrl,
                ),
                _Step4Evidencia(
                  imageFiles: _imageFiles,
                  onPickImage: _pickImage,
                  onRemove: (i) => setState(() => _imageFiles.removeAt(i)),
                ),
              ],
            ),
          ),
          _BottomNav(
            currentStep: _currentStep,
            totalSteps: _stepLabels.length,
            isSubmitting: _isSubmitting,
            onBack: _back,
            onNext: _next,
            onSave: _submit,
          ),
        ],
      ),
    );
  }
}

// ─── Step Tab Bar ─────────────────────────────────────────────────────────────

class _StepTabBar extends StatelessWidget {
  final int currentStep;
  final List<String> labels;

  const _StepTabBar({required this.currentStep, required this.labels});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: List.generate(labels.length * 2 - 1, (i) {
          if (i.isOdd) {
            final done = (i ~/ 2) < currentStep;
            return Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: done ? cs.primary : cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            );
          }
          final idx = i ~/ 2;
          return _StepDot(
            index: idx,
            label: labels[idx],
            isActive: idx == currentStep,
            isDone: idx < currentStep,
          );
        }),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  final int index;
  final String label;
  final bool isActive;
  final bool isDone;

  const _StepDot({
    required this.index,
    required this.label,
    required this.isActive,
    required this.isDone,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final Color circleColor;
    final Color circleTextColor;
    Widget circleChild;

    if (isDone) {
      circleColor = cs.primary;
      circleTextColor = cs.onPrimary;
      circleChild = Icon(Icons.check_rounded, size: 15, color: circleTextColor);
    } else if (isActive) {
      circleColor = cs.primary;
      circleTextColor = cs.onPrimary;
      circleChild = Text(
        '${index + 1}',
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: circleTextColor),
      );
    } else {
      circleColor = cs.surfaceContainerHigh;
      circleTextColor = cs.onSurfaceVariant;
      circleChild = Text(
        '${index + 1}',
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: circleTextColor),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: cs.primary.withOpacity(0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    )
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: circleChild,
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive
                ? cs.primary
                : isDone
                    ? cs.onSurface
                    : cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ─── Step 1 : Tipo + Severidad ────────────────────────────────────────────────

class _Step1Tipo extends StatelessWidget {
  final String? tipoIncidente;
  final String? gradoSeveridad;
  final ValueChanged<String?> onTipoChanged;
  final ValueChanged<String?> onGradoChanged;

  const _Step1Tipo({
    required this.tipoIncidente,
    required this.gradoSeveridad,
    required this.onTipoChanged,
    required this.onGradoChanged,
  });

  static const _severityAccent = {
    'Bajo': Color(0xFF0891B2),
    'Medio': Color(0xFFD97706),
    'Alto': Color(0xFFDC2626),
    'Crítico': Color(0xFF991B1B),
  };

  static const _severityIcon = {
    'Bajo': Icons.check_circle_outline_rounded,
    'Medio': Icons.info_outline_rounded,
    'Alto': Icons.error_outline_rounded,
    'Crítico': Icons.warning_amber_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      children: [
        Text('Tipo de Incidente *',
            style: tt.titleSmall
                ?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 0.2)),
        const SizedBox(height: 10),
        ...kTiposIncidente.map((tipo) {
          final selected = tipoIncidente == tipo;
          return GestureDetector(
            onTap: () => onTipoChanged(tipo),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(bottom: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: selected ? cs.primaryContainer : cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? cs.primary : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tipo,
                      style: TextStyle(
                        fontSize: 14,
                        color: selected
                            ? cs.onPrimaryContainer
                            : cs.onSurfaceVariant,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 20),
        Text('Nivel de Severidad *',
            style: tt.titleSmall
                ?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 0.2)),
        const SizedBox(height: 10),
        Row(
          children: kGradosSeveridad.map((grado) {
            final selected = gradoSeveridad == grado;
            final accent = _severityAccent[grado]!;
            final icon = _severityIcon[grado]!;
            return Expanded(
              child: GestureDetector(
                onTap: () => onGradoChanged(grado),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: selected ? accent : cs.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? accent : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: accent.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            )
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        color: selected ? Colors.white : cs.onSurfaceVariant,
                        size: 22,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        grado,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color:
                              selected ? Colors.white : cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ─── Step 2 : Ubicación ───────────────────────────────────────────────────────

class _Step2Ubicacion extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String? areaAfectada;
  final TextEditingController ubicacionCtrl;
  final DateTime fecha;
  final ValueChanged<String?> onAreaChanged;
  final VoidCallback onPickDate;

  const _Step2Ubicacion({
    required this.formKey,
    required this.areaAfectada,
    required this.ubicacionCtrl,
    required this.fecha,
    required this.onAreaChanged,
    required this.onPickDate,
  });

  String _formatFecha(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}   $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        children: [
          DropdownButtonFormField<String>(
            value: areaAfectada,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Área Afectada *',
              prefixIcon: Icon(Icons.business_outlined),
            ),
            items: kAreasAfectadas
                .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                .toList(),
            onChanged: onAreaChanged,
            validator: (v) => v == null ? 'Selecciona un área' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: ubicacionCtrl,
            decoration: const InputDecoration(
              labelText: 'Lugar Específico *',
              prefixIcon: Icon(Icons.location_on_outlined),
              hintText: 'Ej: Oficina 201, Piso 2, Edificio A...',
              alignLabelWithHint: true,
            ),
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Ingresa el lugar' : null,
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: onPickDate,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Fecha y Hora *',
                prefixIcon: Icon(Icons.calendar_today_outlined),
                suffixIcon: Icon(Icons.edit_calendar_outlined),
              ),
              child: Text(
                _formatFecha(fecha),
                style: TextStyle(
                    fontSize: 15, color: cs.onSurface),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Step 3 : Descripción ─────────────────────────────────────────────────────

class _Step3Descripcion extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController descripcionCtrl;
  final TextEditingController recomendacionCtrl;

  const _Step3Descripcion({
    required this.formKey,
    required this.descripcionCtrl,
    required this.recomendacionCtrl,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        children: [
          TextFormField(
            controller: descripcionCtrl,
            decoration: const InputDecoration(
              labelText: 'Descripción del Incidente *',
              hintText: 'Sea lo más específico posible sobre lo ocurrido...',
              helperText:
                  'Describe qué ocurrió, cómo ocurrió y las circunstancias',
              prefixIcon: Padding(
                padding: EdgeInsets.only(bottom: 80),
                child: Icon(Icons.description_outlined),
              ),
              alignLabelWithHint: true,
            ),
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Ingresa la descripción del incidente'
                : null,
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: recomendacionCtrl,
            decoration: const InputDecoration(
              labelText: 'Recomendaciones (opcional)',
              hintText:
                  'Ej: Mejorar la señalización, capacitación adicional...',
              helperText:
                  '¿Qué acciones sugieres para prevenir este incidente?',
              prefixIcon: Padding(
                padding: EdgeInsets.only(bottom: 60),
                child: Icon(Icons.lightbulb_outline_rounded),
              ),
              alignLabelWithHint: true,
            ),
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
    );
  }
}

// ─── Step 4 : Evidencia ───────────────────────────────────────────────────────

class _Step4Evidencia extends StatelessWidget {
  final List<XFile> imageFiles;
  final Future<void> Function(ImageSource) onPickImage;
  final void Function(int) onRemove;

  const _Step4Evidencia({
    required this.imageFiles,
    required this.onPickImage,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final remaining = 5 - imageFiles.length;
    final canAdd = remaining > 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Evidencia Fotográfica',
                      style: tt.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Adjunta hasta 5 imágenes (recomendado)',
                    style: tt.bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: imageFiles.isEmpty
                    ? cs.surfaceContainerHigh
                    : cs.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${imageFiles.length}/5',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: imageFiles.isEmpty
                      ? cs.onSurfaceVariant
                      : cs.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (imageFiles.isNotEmpty) ...[
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: imageFiles.length,
            itemBuilder: (ctx, i) => _ImageThumbnail(
              file: imageFiles[i],
              index: i,
              onRemove: () => onRemove(i),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (canAdd)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onPickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Cámara'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onPickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galería'),
                ),
              ),
            ],
          ),
        if (!canAdd)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline_rounded,
                    color: cs.primary, size: 16),
                const SizedBox(width: 6),
                Text(
                  'Máximo de 5 imágenes alcanzado',
                  style: TextStyle(color: cs.primary, fontSize: 13),
                ),
              ],
            ),
          ),
        if (imageFiles.isEmpty) ...[
          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                Icon(Icons.camera_alt_outlined,
                    size: 48, color: cs.onSurfaceVariant.withOpacity(0.4)),
                const SizedBox(height: 8),
                Text(
                  'Sin imágenes adjuntas',
                  style: tt.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant.withOpacity(0.6)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ImageThumbnail extends StatelessWidget {
  final XFile file;
  final int index;
  final VoidCallback onRemove;

  const _ImageThumbnail({
    required this.file,
    required this.index,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.file(
            File(file.path),
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close_rounded,
                  color: Colors.white, size: 13),
            ),
          ),
        ),
        Positioned(
          bottom: 4,
          left: 6,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Bottom Navigation ────────────────────────────────────────────────────────

class _BottomNav extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final bool isSubmitting;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onSave;

  const _BottomNav({
    required this.currentStep,
    required this.totalSteps,
    required this.isSubmitting,
    required this.onBack,
    required this.onNext,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final isLast = currentStep == totalSteps - 1;
    final isFirst = currentStep == 0;

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Row(
          children: [
            if (!isFirst) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Anterior'),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: isLast
                  ? FilledButton.icon(
                      onPressed: isSubmitting ? null : onSave,
                      icon: isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.save_outlined, size: 18),
                      label: Text(isSubmitting ? 'Guardando...' : 'Guardar'),
                    )
                  : FilledButton.icon(
                      onPressed: onNext,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: const Text('Siguiente'),
                      iconAlignment: IconAlignment.end,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
