import 'package:flutter/material.dart';

class StatusStyle {
  final Color bg;
  final Color text;
  const StatusStyle({required this.bg, required this.text});
}

StatusStyle getSeveridadStyle(String severidad) {
  return switch (severidad) {
    'Crítico' => StatusStyle(bg: const Color(0xFFFEE2E2), text: const Color(0xFF991B1B)),
    'Alto'    => StatusStyle(bg: const Color(0xFFFFEDD5), text: const Color(0xFF9A3412)),
    'Medio'   => StatusStyle(bg: const Color(0xFFFEF3C7), text: const Color(0xFF92400E)),
    _         => StatusStyle(bg: const Color(0xFFD1FAE5), text: const Color(0xFF065F46)),
  };
}

StatusStyle getEstadoStyle(String estado) {
  return switch (estado) {
    'Pendiente'    => StatusStyle(bg: const Color(0xFFFEF3C7), text: const Color(0xFF92400E)),
    'En Revisión'  => StatusStyle(bg: const Color(0xFFDBEAFE), text: const Color(0xFF1E40AF)),
    'Resuelto'     => StatusStyle(bg: const Color(0xFFD1FAE5), text: const Color(0xFF065F46)),
    _              => StatusStyle(bg: const Color(0xFFF1F5F9), text: const Color(0xFF475569)),
  };
}

IconData getSeveridadIcon(String severidad) {
  return switch (severidad) {
    'Crítico' => Icons.warning_rounded,
    'Alto'    => Icons.error_rounded,
    'Medio'   => Icons.info_rounded,
    _         => Icons.check_circle_rounded,
  };
}

String formatRelativeDate(DateTime dt) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));
  final date = DateTime(dt.year, dt.month, dt.day);

  if (date == today) return 'Hoy';
  if (date == yesterday) return 'Ayer';

  const months = [
    '', 'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
  ];
  return '${dt.day} ${months[dt.month]}';
}

String formatDateTime(DateTime dt) {
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final h = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return '$d/$m/${dt.year} • $h:$min';
}

String formatShortDate(String isoDate) {
  try {
    final dt = DateTime.parse(isoDate).toLocal();
    const months = [
      '', 'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
    ];
    return '${dt.day} ${months[dt.month]}';
  } catch (_) {
    return isoDate;
  }
}

String formatFullDate(String isoDate) {
  try {
    final dt = DateTime.parse(isoDate).toLocal();
    const months = [
      '', 'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
    ];
    return '${dt.day} ${months[dt.month]} ${dt.year}';
  } catch (_) {
    return isoDate;
  }
}

String formatDateTimeFromIso(String isoDate) {
  try {
    final dt = DateTime.parse(isoDate).toLocal();
    return formatDateTime(dt);
  } catch (_) {
    return isoDate;
  }
}

bool isOverdue(String? deadlineIso, String estado) {
  if (deadlineIso == null) return false;
  if (estado == 'Resuelto' || estado == 'Cerrado') return false;
  try {
    return DateTime.parse(deadlineIso).isBefore(DateTime.now());
  } catch (_) {
    return false;
  }
}
