import 'package:flutter/material.dart';
import '../utils/incident_utils.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.style});

  final String label;
  final StatusStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: style.text,
        ),
      ),
    );
  }
}

class SeveridadBadge extends StatelessWidget {
  const SeveridadBadge({super.key, required this.severidad});
  final String severidad;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: severidad,
      style: getSeveridadStyle(severidad),
    );
  }
}

class EstadoBadge extends StatelessWidget {
  const EstadoBadge({super.key, required this.estado});
  final String estado;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: estado,
      style: getEstadoStyle(estado),
    );
  }
}
