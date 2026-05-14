class HistorialUser {
  final String nombre;
  final String apellido;

  const HistorialUser({required this.nombre, required this.apellido});

  factory HistorialUser.fromJson(Map<String, dynamic> json) => HistorialUser(
        nombre: json['nombre'] as String? ?? '',
        apellido: json['apellido'] as String? ?? '',
      );

  String get fullName => '$nombre $apellido'.trim();
}

class HistorialEstado {
  final String estado;
  final String fecha;
  final HistorialUser? usuario;
  final String? notas;

  const HistorialEstado({
    required this.estado,
    required this.fecha,
    this.usuario,
    this.notas,
  });

  factory HistorialEstado.fromJson(Map<String, dynamic> json) => HistorialEstado(
        estado: json['estado'] as String? ?? '',
        fecha: json['fecha'] as String? ?? '',
        usuario: json['usuario'] is Map<String, dynamic>
            ? HistorialUser.fromJson(json['usuario'] as Map<String, dynamic>)
            : null,
        notas: json['notas'] as String?,
      );
}

class IncidenciaUser {
  final String id;
  final String name;
  final String lname;

  const IncidenciaUser({
    required this.id,
    required this.name,
    required this.lname,
  });

  String get fullName => '$name $lname'.trim();

  factory IncidenciaUser.fromJson(Map<String, dynamic> json) => IncidenciaUser(
        id: json['_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        lname: json['lname'] as String? ?? '',
      );
}

class Incidencia {
  final String id;
  final String tipoIncidente;
  final String ubicacion;
  final String areaAfectada;
  final String gradoSeveridad;
  final String estado;
  final String descripcion;
  final String? recomendacion;
  final String fecha;
  final List<String> imagenes;
  final List<String> imagenesResolucion;
  final IncidenciaUser? user;
  final IncidenciaUser? asigned;
  final String? deadline;
  final List<HistorialEstado> historialEstados;
  final String createdAt;

  const Incidencia({
    required this.id,
    required this.tipoIncidente,
    required this.ubicacion,
    required this.areaAfectada,
    required this.gradoSeveridad,
    required this.estado,
    required this.descripcion,
    this.recomendacion,
    required this.fecha,
    this.imagenes = const [],
    this.imagenesResolucion = const [],
    this.user,
    this.asigned,
    this.deadline,
    this.historialEstados = const [],
    required this.createdAt,
  });

  factory Incidencia.fromJson(Map<String, dynamic> json) => Incidencia(
        id: json['_id'] as String? ?? '',
        tipoIncidente: json['tipoIncidente'] as String? ?? '',
        ubicacion: json['ubicacion'] as String? ?? '',
        areaAfectada: json['areaAfectada'] as String? ?? '',
        gradoSeveridad: json['gradoSeveridad'] as String? ?? '',
        estado: json['estado'] as String? ?? 'Pendiente',
        descripcion: json['descripcion'] as String? ?? '',
        recomendacion: json['recomendacion'] as String?,
        fecha: json['fecha'] as String? ?? json['createdAt'] as String? ?? '',
        imagenes: (json['imagenes'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        imagenesResolucion:
            (json['imagenesResolucion'] as List<dynamic>?)
                    ?.map((e) => e as String)
                    .toList() ??
                [],
        user: json['user'] is Map<String, dynamic>
            ? IncidenciaUser.fromJson(json['user'] as Map<String, dynamic>)
            : null,
        asigned: json['asigned'] is Map<String, dynamic>
            ? IncidenciaUser.fromJson(json['asigned'] as Map<String, dynamic>)
            : null,
        deadline: json['deadline'] as String?,
        historialEstados: (json['historialEstados'] as List<dynamic>?)
                ?.map((e) =>
                    HistorialEstado.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        createdAt: json['createdAt'] as String? ?? '',
      );
}

// ─── Constants ───────────────────────────────────────────────────────────────

const kTiposIncidente = [
  'Acto Inseguro / Subestándar',
  'Condición Insegura / Subestándar',
  'Incidente de Trabajo (Sin lesión)',
  'Accidente de Trabajo',
  'Daño a la propiedad',
  'Daño ambiental',
  'Desviación a procedimiento / estándar',
];

const kAreasAfectadas = [
  'Servicios',
  'Proyectos',
  'UN VA',
  'UN AU',
  'UN AI',
  'QHSE',
  'Asistente de Gerencia',
  'Ventas internas',
  'Contabilidad y Finanzas',
  'Logística',
  'Compras e Importaciones',
  'Almacén y Distribución',
  'Gerencia',
  'Operaciones',
  'TD',
  'Marketing',
  'Administración Financiera',
];

const kGradosSeveridad = ['Bajo', 'Medio', 'Alto', 'Crítico'];

const kEstados = ['Pendiente', 'En Revisión', 'Resuelto', 'Cerrado'];
