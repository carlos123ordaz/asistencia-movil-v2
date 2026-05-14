import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

// ─── Model ───────────────────────────────────────────────────────────────────

enum _Tool { draw, arrow, rectangle, circle }

class _Annotation {
  const _Annotation({
    required this.tool,
    required this.points,
    required this.color,
  });
  final _Tool tool;
  final List<Offset> points;
  final Color color;
}

// ─── Screen ──────────────────────────────────────────────────────────────────

class ImageAnnotationScreen extends StatefulWidget {
  const ImageAnnotationScreen({super.key, required this.imageFile});
  final XFile imageFile;

  @override
  State<ImageAnnotationScreen> createState() => _ImageAnnotationScreenState();
}

class _ImageAnnotationScreenState extends State<ImageAnnotationScreen> {
  final _repaintKey = GlobalKey();

  _Tool _tool = _Tool.draw;
  Color _color = const Color(0xFFFF0000);

  List<_Annotation> _annotations = [];
  List<Offset> _currentPoints = [];

  // Undo/redo history: each entry is the full annotations list at that point
  final List<List<_Annotation>> _history = [];
  int _historyIndex = -1;

  bool _saving = false;

  static const _colors = [
    Color(0xFFFF0000), // red
    Color(0xFFFFD700), // yellow
    Color(0xFF22C55E), // green
    Color(0xFF3B82F6), // blue
    Color(0xFFFFFFFF), // white
    Color(0xFF000000), // black
  ];

  // ─── Drawing ────────────────────────────────────────────────────────────────

  void _onPanStart(DragStartDetails d) =>
      setState(() => _currentPoints = [d.localPosition]);

  void _onPanUpdate(DragUpdateDetails d) => setState(
      () => _currentPoints = [..._currentPoints, d.localPosition]);

  void _onPanEnd(DragEndDetails _) {
    if (_currentPoints.length < 2) {
      setState(() => _currentPoints = []);
      return;
    }
    final annotation = _Annotation(
      tool: _tool,
      points: List.unmodifiable(_currentPoints),
      color: _color,
    );
    final next = [..._annotations, annotation];
    // Truncate forward history
    final truncated = _history.sublist(0, _historyIndex + 1);
    truncated.add(next);
    setState(() {
      _annotations = next;
      _history.clear();
      _history.addAll(truncated);
      _historyIndex = truncated.length - 1;
      _currentPoints = [];
    });
  }

  // ─── History ────────────────────────────────────────────────────────────────

  void _undo() {
    if (_historyIndex <= 0) {
      setState(() {
        _annotations = [];
        _historyIndex = -1;
      });
    } else {
      setState(() {
        _historyIndex--;
        _annotations = List.from(_history[_historyIndex]);
      });
    }
  }

  void _redo() {
    if (_historyIndex >= _history.length - 1) return;
    setState(() {
      _historyIndex++;
      _annotations = List.from(_history[_historyIndex]);
    });
  }

  void _clearAll() {
    if (_annotations.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Limpiar anotaciones'),
        content: const Text('¿Eliminar todas las anotaciones?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              final next = <_Annotation>[];
              _history.add(next);
              setState(() {
                _annotations = next;
                _historyIndex = _history.length - 1;
              });
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Limpiar'),
          ),
        ],
      ),
    );
  }

  // ─── Save ────────────────────────────────────────────────────────────────────

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final boundary = _repaintKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();

      final dir = await getTemporaryDirectory();
      final file = File(
          '${dir.path}/annotated_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);

      if (mounted) Navigator.pop<XFile>(context, XFile(file.path));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar la imagen anotada'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ─── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final canUndo = _annotations.isNotEmpty || _historyIndex > 0;
    final canRedo = _historyIndex < _history.length - 1;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  _HeaderBtn(
                    icon: Icons.close,
                    onTap: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Anotar imagen',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _HeaderBtn(
                    icon: _saving ? null : Icons.check,
                    color: const Color(0xFF10B981),
                    loading: _saving,
                    onTap: _save,
                  ),
                ],
              ),
            ),

            // Canvas area
            Expanded(
              child: RepaintBoundary(
                key: _repaintKey,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Photo
                    Image.file(
                      File(widget.imageFile.path),
                      fit: BoxFit.contain,
                    ),
                    // Drawing layer
                    GestureDetector(
                      onPanStart: _onPanStart,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: CustomPaint(
                        painter: _AnnotationPainter(
                          annotations: _annotations,
                          currentPoints: _currentPoints,
                          currentTool: _tool,
                          currentColor: _color,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Tools panel
            Container(
              color: const Color(0xE6111827),
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
              child: Column(
                children: [
                  // Undo / Redo / Clear
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ActionBtn(
                        icon: Icons.undo_rounded,
                        label: 'Deshacer',
                        enabled: canUndo,
                        onTap: _undo,
                      ),
                      const SizedBox(width: 12),
                      _ActionBtn(
                        icon: Icons.redo_rounded,
                        label: 'Rehacer',
                        enabled: canRedo,
                        onTap: _redo,
                      ),
                      const SizedBox(width: 12),
                      _ActionBtn(
                        icon: Icons.delete_outline_rounded,
                        label: 'Limpiar',
                        enabled: _annotations.isNotEmpty,
                        onTap: _clearAll,
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Tool selector
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ToolBtn(
                        icon: Icons.edit_rounded,
                        label: 'Dibujar',
                        selected: _tool == _Tool.draw,
                        onTap: () => setState(() => _tool = _Tool.draw),
                      ),
                      _ToolBtn(
                        icon: Icons.arrow_forward_rounded,
                        label: 'Flecha',
                        selected: _tool == _Tool.arrow,
                        onTap: () => setState(() => _tool = _Tool.arrow),
                      ),
                      _ToolBtn(
                        icon: Icons.crop_square_rounded,
                        label: 'Rectángulo',
                        selected: _tool == _Tool.rectangle,
                        onTap: () =>
                            setState(() => _tool = _Tool.rectangle),
                      ),
                      _ToolBtn(
                        icon: Icons.radio_button_unchecked_rounded,
                        label: 'Círculo',
                        selected: _tool == _Tool.circle,
                        onTap: () => setState(() => _tool = _Tool.circle),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Color picker
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: _colors.map((c) {
                      final isSelected = c == _color;
                      return GestureDetector(
                        onTap: () => setState(() => _color = c),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          width: isSelected ? 38 : 32,
                          height: isSelected ? 38 : 32,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? Colors.white
                                  : Colors.white24,
                              width: isSelected ? 3 : 1,
                            ),
                          ),
                          child: isSelected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: c == Colors.white ||
                                          c ==
                                              const Color(0xFFFFD700)
                                      ? Colors.black
                                      : Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Painter ─────────────────────────────────────────────────────────────────

class _AnnotationPainter extends CustomPainter {
  const _AnnotationPainter({
    required this.annotations,
    required this.currentPoints,
    required this.currentTool,
    required this.currentColor,
  });

  final List<_Annotation> annotations;
  final List<Offset> currentPoints;
  final _Tool currentTool;
  final Color currentColor;

  @override
  void paint(Canvas canvas, Size size) {
    for (final a in annotations) {
      _draw(canvas, a.tool, a.points, a.color, preview: false);
    }
    if (currentPoints.length >= 2) {
      _draw(canvas, currentTool, currentPoints, currentColor, preview: true);
    }
  }

  Paint _stroke(Color color, {double alpha = 1.0}) => Paint()
    ..color = color.withValues(alpha: alpha)
    ..strokeWidth = 4.0
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  void _draw(
    Canvas canvas,
    _Tool tool,
    List<Offset> pts,
    Color color, {
    required bool preview,
  }) {
    final opacity = preview ? 0.65 : 1.0;
    final paint = _stroke(color, alpha: opacity);

    switch (tool) {
      case _Tool.draw:
        final path = Path()..moveTo(pts[0].dx, pts[0].dy);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].dx, pts[i].dy);
        }
        canvas.drawPath(path, paint);

      case _Tool.arrow:
        final start = pts.first;
        final end = pts.last;
        canvas.drawLine(start, end, paint);
        if (!preview) _drawArrowHead(canvas, start, end, color);

      case _Tool.rectangle:
        canvas.drawRect(Rect.fromPoints(pts.first, pts.last), paint);

      case _Tool.circle:
        final radius = (pts.last - pts.first).distance;
        canvas.drawCircle(pts.first, radius, paint);
    }
  }

  void _drawArrowHead(
      Canvas canvas, Offset start, Offset end, Color color) {
    final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
    const len = 22.0;
    const spread = math.pi / 6;
    final p1 = end -
        Offset(len * math.cos(angle - spread), len * math.sin(angle - spread));
    final p2 = end -
        Offset(len * math.cos(angle + spread), len * math.sin(angle + spread));
    final path = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(
        path, Paint()..color = color..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_AnnotationPainter old) =>
      old.annotations != annotations ||
      old.currentPoints != currentPoints ||
      old.currentTool != currentTool ||
      old.currentColor != currentColor;
}

// ─── Small widgets ────────────────────────────────────────────────────────────

class _HeaderBtn extends StatelessWidget {
  const _HeaderBtn({
    required this.onTap,
    this.icon,
    this.color = Colors.white24,
    this.loading = false,
  });
  final IconData? icon;
  final Color color;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration:
            BoxDecoration(color: color, shape: BoxShape.circle),
        child: loading
            ? const Padding(
                padding: EdgeInsets.all(10),
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? Colors.white : Colors.white30;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: enabled ? Colors.white12 : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF3B82F6).withValues(alpha: 0.25)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? const Color(0xFF3B82F6)
                : Colors.transparent,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 22,
              color: selected
                  ? const Color(0xFF3B82F6)
                  : Colors.white60,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? const Color(0xFF3B82F6)
                    : Colors.white60,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
