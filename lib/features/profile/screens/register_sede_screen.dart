import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/profile_provider.dart';

enum _Step { locating, confirm, registering, error }

class RegisterSedeScreen extends ConsumerStatefulWidget {
  const RegisterSedeScreen({super.key});

  @override
  ConsumerState<RegisterSedeScreen> createState() => _RegisterSedeScreenState();
}

class _RegisterSedeScreenState extends ConsumerState<RegisterSedeScreen> {
  _Step _step = _Step.locating;
  Position? _position;
  String? _locationError;
  final _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _requestLocation();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestLocation() async {
    setState(() {
      _step = _Step.locating;
      _locationError = null;
    });

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Permiso de ubicación denegado');
        }
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Permiso denegado permanentemente. '
          'Ve a Ajustes para habilitarlo.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      setState(() {
        _position = position;
        _step = _Step.confirm;
      });
    } catch (e) {
      setState(() {
        _locationError = e.toString().replaceAll('Exception: ', '');
        _step = _Step.error;
      });
    }
  }

  void _showNameDialog() {
    final user = ref.read(authNotifierProvider).user;
    _nameCtrl.text = user?.sede?.nombre ?? '';

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nombre de la sede'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ingresa un nombre para identificar esta sede.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              maxLength: 60,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'Ej: Sede Principal',
                counterText: '',
              ),
              onSubmitted: (_) {
                if (_nameCtrl.text.trim().isNotEmpty) {
                  Navigator.of(context).pop();
                  _confirmRegistration();
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _nameCtrl,
            builder: (context, value, child) => FilledButton(
              onPressed: value.text.trim().isEmpty
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      _confirmRegistration();
                    },
              child: const Text('Confirmar'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRegistration() async {
    final nombre = _nameCtrl.text.trim();
    if (nombre.isEmpty || _position == null) return;

    setState(() => _step = _Step.registering);

    final ok = await ref.read(sedeRegistrationProvider.notifier).registerSede(
          latitude: _position!.latitude,
          longitude: _position!.longitude,
          nombre: nombre,
        );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sede registrada correctamente'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    } else {
      final error =
          ref.read(sedeRegistrationProvider).error ?? 'Error desconocido';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      setState(() => _step = _Step.confirm);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = ref.watch(authNotifierProvider).user;
    final alreadyHasSede = user?.sede != null;

    return Scaffold(
      backgroundColor: cs.surfaceContainerLow,
      appBar: AppBar(
        title: Text(alreadyHasSede ? 'Actualizar Sede' : 'Registrar Sede'),
        backgroundColor: cs.surface,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Icon
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: _step == _Step.error
                          ? cs.errorContainer
                          : cs.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _step == _Step.error
                          ? Icons.warning_amber_rounded
                          : Icons.location_on_rounded,
                      size: 40,
                      color: _step == _Step.error
                          ? cs.onErrorContainer
                          : cs.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Title
                  Text(
                    alreadyHasSede ? 'Actualizar Sede' : 'Registrar Sede',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Content per step
                  _buildStepContent(cs, alreadyHasSede),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepContent(ColorScheme cs, bool alreadyHasSede) {
    switch (_step) {
      case _Step.locating:
        return Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              'Detectando tu ubicación actual...',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        );

      case _Step.confirm:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              alreadyHasSede
                  ? 'Se actualizará la sede usando tu ubicación actual.'
                  : 'Se registrará una nueva sede usando tu ubicación actual.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _showNameDialog,
              child: Text(
                alreadyHasSede ? 'Actualizar sede' : 'Registrar sede',
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Cancelar'),
            ),
          ],
        );

      case _Step.registering:
        return Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              'Registrando sede...',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        );

      case _Step.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _locationError ??
                  'No se pudo obtener la ubicación. Verifica que el GPS esté activado.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: cs.error),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _requestLocation,
              child: const Text('Reintentar'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Cancelar'),
            ),
          ],
        );
    }
  }
}
