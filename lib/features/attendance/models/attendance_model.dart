class AsistenciaData {
  final String? entrada;
  final String? salida;
  final double? horasTrabajadas;
  final bool? validoEntrada;
  final bool? validoSalida;

  const AsistenciaData({
    this.entrada,
    this.salida,
    this.horasTrabajadas,
    this.validoEntrada,
    this.validoSalida,
  });

  bool get isWorking => entrada != null && salida == null;

  factory AsistenciaData.fromJson(Map<String, dynamic> json) => AsistenciaData(
        entrada: json['entrada'] as String?,
        salida: json['salida'] as String?,
        horasTrabajadas: (json['horas_trabajadas'] as num?)?.toDouble(),
        validoEntrada: json['valido_entrada'] as bool?,
        validoSalida: json['valido_salida'] as bool?,
      );
}

class AttendanceMarkResponse {
  final bool success;
  final bool verified;
  final String? tipo;
  final String? timestamp;
  final String? message;
  final AsistenciaData? attendance;
  final bool? validacionUbicacion;

  const AttendanceMarkResponse({
    required this.success,
    required this.verified,
    this.tipo,
    this.timestamp,
    this.message,
    this.attendance,
    this.validacionUbicacion,
  });

  factory AttendanceMarkResponse.fromJson(Map<String, dynamic> json) {
    AsistenciaData? attendance;
    if (json['attendance'] is Map<String, dynamic>) {
      attendance =
          AsistenciaData.fromJson(json['attendance'] as Map<String, dynamic>);
    }

    bool? validacionUbicacion;
    if (json['validacion_ubicacion'] is Map<String, dynamic>) {
      validacionUbicacion =
          (json['validacion_ubicacion'] as Map<String, dynamic>)['valido']
              as bool?;
    }

    return AttendanceMarkResponse(
      success: json['success'] as bool? ?? false,
      verified: json['verified'] as bool? ?? false,
      tipo: json['tipo'] as String?,
      timestamp: json['timestamp'] as String?,
      message: json['message'] as String?,
      attendance: attendance,
      validacionUbicacion: validacionUbicacion,
    );
  }
}
