import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../shared/models/user_model.dart';
import '../models/attendance_model.dart';
import '../providers/attendance_provider.dart';
import 'face_verification_screen.dart';
import '../../auth/providers/auth_provider.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  late final Timer _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (mounted) setState(() => _now = DateTime.now());
      },
    );
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  Future<void> _registrarMarcacion(String userId, bool isWorking) async {
    final result =
        await Navigator.push<FaceVerificationResult>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => FaceVerificationScreen(
          userId: userId,
          tipo: isWorking ? 'salida' : 'entrada',
        ),
      ),
    );

    if (!mounted) return;

    if (result?.success == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result!.message),
          backgroundColor: const Color(0xFF1565C0),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      ref.read(attendanceProvider.notifier).load(userId);
    }
  }

  String _formatHora(String isoString, {bool withSeconds = false}) {
    final dt = DateTime.tryParse(isoString);
    if (dt == null) return '--';
    final local = dt.toLocal();
    return withSeconds
        ? DateFormat('HH:mm:ss').format(local)
        : DateFormat('HH:mm').format(local);
  }

  String get _greeting {
    final h = _now.hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  int _calcWorkedMinutes(AsistenciaData? asistencia) {
    if (asistencia?.entrada == null) return 0;
    if (asistencia!.horasTrabajadas != null &&
        asistencia.horasTrabajadas! > 0) {
      return (asistencia.horasTrabajadas! * 60).round();
    }
    if (asistencia.isWorking) {
      final entradaDt = DateTime.tryParse(asistencia.entrada!);
      if (entradaDt != null) {
        return _now.difference(entradaDt).inMinutes.clamp(0, 99999);
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).user;
    final state = ref.watch(attendanceProvider);
    final asistencia = state.asistencia;
    final isWorking = asistencia?.isWorking ?? false;

    final dateStr = DateFormat("EEEE, d 'de' MMMM", 'es').format(_now);
    final timeStr = DateFormat('HH:mm').format(_now);

    final workedMinutes = _calcWorkedMinutes(asistencia);
    final workedLabel = workedMinutes > 0
        ? '${workedMinutes ~/ 60}h ${workedMinutes % 60}m'
        : '--';

    final marcaciones = <({String tipo, String hora, bool? valida})>[
      if (asistencia?.entrada != null)
        (
          tipo: 'entrada',
          hora: asistencia!.entrada!,
          valida: asistencia.validoEntrada
        ),
      if (asistencia?.salida != null)
        (
          tipo: 'salida',
          hora: asistencia!.salida!,
          valida: asistencia.validoSalida
        ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: RefreshIndicator(
        onRefresh: () async {
          if (user?.id != null) {
            await ref.read(attendanceProvider.notifier).load(user!.id);
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              expandedHeight: 180,
              pinned: true,
              stretch: true,
              backgroundColor: const Color(0xFF1565C0),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              automaticallyImplyLeading: false,
              title: const Text(
                'Asistencia',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.pin,
                background: _AttendanceHeader(
                  greeting: _greeting,
                  user: user,
                  isWorking: isWorking,
                ),
              ),
            ),
            if (state.isLoading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Hero card
                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dateStr,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            timeStr,
                            style: const TextStyle(
                              fontSize: 46,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: isWorking
                                      ? const Color(0xFF0F8A4B)
                                      : const Color(0xFF9CA3AF),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isWorking
                                    ? 'En jornada'
                                    : 'Sin jornada activa',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: isWorking
                                      ? const Color(0xFF0F8A4B)
                                      : const Color(0xFF6B7280),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: user?.id != null
                                  ? () =>
                                      _registrarMarcacion(user!.id, isWorking)
                                  : null,
                              icon: Icon(
                                  isWorking ? Icons.logout : Icons.login),
                              label: Text(isWorking
                                  ? 'Marcar salida'
                                  : 'Marcar entrada'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isWorking
                                    ? const Color(0xFFC03D3D)
                                    : const Color(0xFF1976D2),
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 15),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Summary card
                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Hoy',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _StatItem(
                                label: 'Entrada',
                                value: asistencia?.entrada != null
                                    ? _formatHora(asistencia!.entrada!)
                                    : '--',
                              ),
                              _StatItem(
                                label: 'Salida',
                                value: asistencia?.salida != null
                                    ? _formatHora(asistencia!.salida!)
                                    : '--',
                              ),
                              _StatItem(
                                  label: 'Tiempo', value: workedLabel),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // History section
                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Historial de hoy',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF111827),
                                ),
                              ),
                              if (marcaciones.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF111827),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Text(
                                    '${marcaciones.length}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (marcaciones.isEmpty)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 24,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Sin registros hoy',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Column(
                              children: marcaciones
                                  .map((m) => _MarcacionItem(
                                        tipo: m.tipo,
                                        hora: m.hora,
                                        valida: m.valida,
                                        formatHora: (h) =>
                                            _formatHora(h, withSeconds: true),
                                      ))
                                  .toList(),
                            ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Attendance Header ────────────────────────────────────────────────────────

class _AttendanceHeader extends StatelessWidget {
  final String greeting;
  final User? user;
  final bool isWorking;

  const _AttendanceHeader({
    required this.greeting,
    required this.user,
    required this.isWorking,
  });

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top + kToolbarHeight;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D47A1), Color(0xFF1976D2)],
        ),
      ),
      padding: EdgeInsets.fromLTRB(20, topPad - 8, 20, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Avatar
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.15),
              border: Border.all(
                  color: Colors.white.withOpacity(0.35), width: 2),
            ),
            child: ClipOval(
              child: user?.photo != null
                  ? CachedNetworkImage(
                      imageUrl: user!.photo!,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => _Initials(user),
                    )
                  : _Initials(user),
            ),
          ),
          const SizedBox(width: 14),
          // Info
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$greeting,',
                  style: const TextStyle(
                    color: Color(0xFFBBDEFB),
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  user?.name ?? 'Usuario',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (user?.position != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    user!.position!,
                    style: const TextStyle(
                      color: Color(0xFFE3F2FD),
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 10),
                _StatusPill(isWorking: isWorking),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  final User? user;
  const _Initials(this.user);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        user?.initials ?? '?',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool isWorking;
  const _StatusPill({required this.isWorking});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(isWorking ? 0.18 : 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isWorking
                  ? const Color(0xFF90CAF9)
                  : Colors.white.withOpacity(0.5),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isWorking ? 'En jornada' : 'Sin jornada activa',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Private widgets ──────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarcacionItem extends StatelessWidget {
  const _MarcacionItem({
    required this.tipo,
    required this.hora,
    required this.formatHora,
    this.valida,
  });
  final String tipo;
  final String hora;
  final bool? valida;
  final String Function(String) formatHora;

  @override
  Widget build(BuildContext context) {
    final esEntrada = tipo == 'entrada';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: esEntrada
                  ? const Color(0xFFE7F6EC)
                  : const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              esEntrada ? Icons.login : Icons.logout,
              size: 18,
              color: esEntrada
                  ? const Color(0xFF0F8A4B)
                  : const Color(0xFFC03D3D),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  esEntrada ? 'Entrada' : 'Salida',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  formatHora(hora),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          Text(
            valida == false ? 'Fuera de rango' : 'Registrado',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: valida == false
                  ? const Color(0xFFC03D3D)
                  : const Color(0xFF0F8A4B),
            ),
          ),
        ],
      ),
    );
  }
}
