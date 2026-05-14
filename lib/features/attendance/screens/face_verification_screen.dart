import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../data/attendance_repository.dart';

typedef FaceVerificationResult = ({bool success, String message});

enum _Status {
  locating,
  noFace,
  tooFar,
  alignFace,
  holdStill,
  capturing,
  verifying,
  error,
}

class FaceVerificationScreen extends ConsumerStatefulWidget {
  const FaceVerificationScreen({
    super.key,
    required this.userId,
    required this.tipo,
  });

  final String userId;
  final String tipo;

  @override
  ConsumerState<FaceVerificationScreen> createState() =>
      _FaceVerificationScreenState();
}

class _FaceVerificationScreenState
    extends ConsumerState<FaceVerificationScreen> {
  CameraController? _camera;
  late final FaceDetector _detector;

  _Status _status = _Status.locating;
  String? _errorMessage;
  double? _latitude;
  double? _longitude;

  bool _processingFrame = false;
  bool _captureLaunched = false;
  int _stableFrames = 0;
  DateTime? _lastCaptureAt;

  static const _stableRequired = 4;
  static const _cooldown = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.fast,
        enableClassification: false,
        enableTracking: true,
        minFaceSize: 0.15,
      ),
    );
    _boot();
  }

  @override
  void dispose() {
    _camera?.dispose();
    _detector.close();
    super.dispose();
  }

  // ─── Init sequence ──────────────────────────────────────────────────────────

  Future<void> _boot() async {
    await _getLocation();
    if (mounted && _latitude != null) await _startCamera();
  }

  Future<void> _getLocation() async {
    if (!mounted) return;
    setState(() => _status = _Status.locating);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _setError('Se necesita acceso a la ubicación para marcar asistencia');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      if (mounted) {
        _latitude = pos.latitude;
        _longitude = pos.longitude;
      }
    } catch (_) {
      _setError('No se pudo obtener tu ubicación. Intenta de nuevo.');
    }
  }

  Future<void> _startCamera() async {
    final cameras = await availableCameras();
    final front = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    final controller = CameraController(
      front,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );

    try {
      await controller.initialize();
    } catch (_) {
      controller.dispose();
      _setError('No se pudo iniciar la cámara frontal');
      return;
    }

    if (!mounted) {
      controller.dispose();
      return;
    }

    _camera = controller;
    setState(() => _status = _Status.noFace);
    await controller.startImageStream(_onFrame);
  }

  // ─── Frame processing ────────────────────────────────────────────────────────

  void _onFrame(CameraImage image) {
    if (_processingFrame) return;
    if (_status == _Status.capturing ||
        _status == _Status.verifying ||
        _status == _Status.error ||
        _status == _Status.locating) return;

    _processingFrame = true;
    _processFrame(image).whenComplete(() => _processingFrame = false);
  }

  Future<void> _processFrame(CameraImage image) async {
    final camera = _camera?.description;
    if (camera == null) return;

    final rotation = InputImageRotationValue.fromRawValue(
            camera.sensorOrientation) ??
        InputImageRotation.rotation0deg;

    final inputImage = _toInputImage(image, rotation);
    if (inputImage == null) return;

    final List<Face> faces;
    try {
      faces = await _detector.processImage(inputImage);
    } catch (_) {
      return;
    }
    if (!mounted) return;

    if (faces.isEmpty) {
      _stableFrames = 0;
      if (_status != _Status.noFace) setState(() => _status = _Status.noFace);
      return;
    }

    // Effective dimensions after rotation
    final bool rotated = rotation == InputImageRotation.rotation90deg ||
        rotation == InputImageRotation.rotation270deg;
    final double effW = (rotated ? image.height : image.width).toDouble();
    final double effH = (rotated ? image.width : image.height).toDouble();

    final face = faces.first;
    final cx = face.boundingBox.center.dx;
    final cy = face.boundingBox.center.dy;
    final fw = face.boundingBox.width;

    final isSized = fw > effW * 0.18 && fw < effW * 0.80;
    final isCentered = cx > effW * 0.28 &&
        cx < effW * 0.72 &&
        cy > effH * 0.25 &&
        cy < effH * 0.75;
    final yaw = face.headEulerAngleY?.abs() ?? 99;
    final roll = face.headEulerAngleZ?.abs() ?? 99;
    final pitch = face.headEulerAngleX?.abs() ?? 99;
    final isAligned = yaw < 15 && roll < 15 && pitch < 15;

    if (!isSized) {
      _stableFrames = 0;
      if (_status != _Status.tooFar) setState(() => _status = _Status.tooFar);
      return;
    }

    if (!isCentered || !isAligned) {
      _stableFrames = 0;
      if (_status != _Status.alignFace) {
        setState(() => _status = _Status.alignFace);
      }
      return;
    }

    _stableFrames++;
    if (_stableFrames < _stableRequired) {
      if (_status != _Status.holdStill) {
        setState(() => _status = _Status.holdStill);
      }
      return;
    }

    final now = DateTime.now();
    if (_lastCaptureAt != null &&
        now.difference(_lastCaptureAt!) < _cooldown) {
      return;
    }

    _triggerCapture();
  }

  InputImage? _toInputImage(
      CameraImage image, InputImageRotation rotation) {
    final format = Platform.isAndroid
        ? InputImageFormat.nv21
        : InputImageFormat.bgra8888;

    final Uint8List bytes;
    if (Platform.isAndroid) {
      final buf = WriteBuffer();
      for (final p in image.planes) buf.putUint8List(p.bytes);
      bytes = buf.done().buffer.asUint8List();
    } else {
      bytes = image.planes[0].bytes;
    }

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes[0].bytesPerRow,
      ),
    );
  }

  // ─── Capture & verify ────────────────────────────────────────────────────────

  void _triggerCapture() {
    if (_captureLaunched) return;
    _captureLaunched = true;
    _lastCaptureAt = DateTime.now();
    _capture();
  }

  Future<void> _capture() async {
    final controller = _camera;
    if (controller == null || !controller.value.isInitialized) return;

    if (mounted) setState(() => _status = _Status.capturing);

    try {
      await controller.stopImageStream();
      final xFile = await controller.takePicture();
      if (!mounted) return;

      setState(() => _status = _Status.verifying);

      final response = await ref.read(attendanceRepositoryProvider).marcar(
            userId: widget.userId,
            tipo: widget.tipo,
            latitude: _latitude!,
            longitude: _longitude!,
            photo: xFile,
          );

      if (!mounted) return;

      if (response.success && response.verified) {
        Navigator.pop<FaceVerificationResult>(
          context,
          (
            success: true,
            message: response.message ?? 'Asistencia registrada correctamente',
          ),
        );
      } else {
        _setError(response.message ?? 'No se pudo verificar tu identidad');
      }
    } catch (e) {
      if (!mounted) return;
      _setError(_parseError(e));
    }
  }

  void _retry() {
    _stableFrames = 0;
    _captureLaunched = false;
    setState(() {
      _status = _Status.noFace;
      _errorMessage = null;
    });
    _camera?.startImageStream(_onFrame);
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _status = _Status.error;
      _errorMessage = message;
    });
  }

  String _parseError(dynamic e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        return data['detail'] as String? ??
            data['message'] as String? ??
            'Error al verificar la asistencia';
      }
    }
    return 'Error al verificar la asistencia';
  }

  // ─── UI ──────────────────────────────────────────────────────────────────────

  Color get _guideBorderColor {
    if (_status == _Status.error) return const Color(0xFFF87171);
    if (_status == _Status.locating) return Colors.white24;
    if (_status == _Status.alignFace ||
        _status == _Status.tooFar ||
        _status == _Status.noFace) return Colors.white38;
    return const Color(0xFF22C55E);
  }

  String get _statusMessage {
    switch (_status) {
      case _Status.locating:
        return 'Obteniendo ubicación...';
      case _Status.noFace:
        return 'Buscando rostro';
      case _Status.tooFar:
        return 'Acércate un poco más';
      case _Status.alignFace:
        return 'Centra tu rostro en la guía';
      case _Status.holdStill:
        return 'Mantente quieto';
      case _Status.capturing:
        return 'Capturando...';
      case _Status.verifying:
        return 'Verificando identidad...';
      case _Status.error:
        return _errorMessage ?? 'Error desconocido';
    }
  }

  String get _helperText {
    if (_status == _Status.error) {
      return 'Corrige el problema y vuelve a intentar cuando estés listo.';
    }
    if (_status == _Status.locating) {
      return 'Abriendo la cámara mientras obtenemos tu ubicación actual.';
    }
    return 'La captura se realiza automáticamente cuando el rostro está listo.';
  }

  bool get _isBusy =>
      _status == _Status.locating ||
      _status == _Status.capturing ||
      _status == _Status.verifying;

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final previewReady =
        camera != null && camera.value.isInitialized;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Camera preview
            if (previewReady)
              _CameraPreviewWidget(controller: camera)
            else
              const ColoredBox(color: Color(0xFF111827)),

            // Dark overlay + guide
            _Overlay(
              guideBorderColor: _guideBorderColor,
              header: _Header(onClose: () => Navigator.pop(context)),
              footer: _Footer(
                statusMessage: _statusMessage,
                helperText: _helperText,
                isBusy: _isBusy,
                showRetry: _status == _Status.error,
                onRetry: _retry,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

class _CameraPreviewWidget extends StatelessWidget {
  const _CameraPreviewWidget({required this.controller});
  final CameraController controller;

  @override
  Widget build(BuildContext context) => CameraPreview(controller);
}

class _Overlay extends StatelessWidget {
  const _Overlay({
    required this.guideBorderColor,
    required this.header,
    required this.footer,
  });

  final Color guideBorderColor;
  final Widget header;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        header,
        Expanded(
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: guideBorderColor,
                  width: 3,
                  strokeAlign: BorderSide.strokeAlignInside,
                ),
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
          ),
        ),
        footer,
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            GestureDetector(
              onTap: onClose,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.close, color: Colors.white),
              ),
            ),
            const Expanded(
              child: Text(
                'Verificación facial',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.statusMessage,
    required this.helperText,
    required this.isBusy,
    required this.showRetry,
    required this.onRetry,
  });

  final String statusMessage;
  final String helperText;
  final bool isBusy;
  final bool showRetry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
        child: Column(
          children: [
            // Status pill
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xC5111827),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isBusy)
                    const Padding(
                      padding: EdgeInsets.only(right: 10),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  Text(
                    statusMessage,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Helper text
            Text(
              helperText,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 13,
                height: 1.4,
              ),
            ),
            // Retry button
            if (showRetry) ...[
              const SizedBox(height: 16),
              GestureDetector(
                onTap: onRetry,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh,
                          size: 18, color: Color(0xFF111827)),
                      SizedBox(width: 8),
                      Text(
                        'Volver a intentar',
                        style: TextStyle(
                          color: Color(0xFF111827),
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
