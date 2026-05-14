import 'dart:convert';

class Sede {
  final String id;
  final String nombre;
  final double latitude;
  final double longitude;
  final double radio;

  const Sede({
    required this.id,
    required this.nombre,
    required this.latitude,
    required this.longitude,
    required this.radio,
  });

  factory Sede.fromJson(Map<String, dynamic> json) => Sede(
        id: json['_id'] as String? ?? '',
        nombre: json['nombre'] as String? ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
        radio: (json['radio'] as num?)?.toDouble() ?? 100.0,
      );

  Map<String, dynamic> toJson() => {
        '_id': id,
        'nombre': nombre,
        'latitude': latitude,
        'longitude': longitude,
        'radio': radio,
      };
}

class User {
  final String id;
  final String name;
  final String lname;
  final String email;
  final String? photo;
  final String? position;
  final String? phone;
  final String? dni;
  final List<dynamic>? areas;
  final Sede? sede;

  const User({
    required this.id,
    required this.name,
    required this.lname,
    required this.email,
    this.photo,
    this.position,
    this.phone,
    this.dni,
    this.areas,
    this.sede,
  });

  String get fullName => '$name $lname'.trim();

  String get initials {
    final n = name.isNotEmpty ? name[0].toUpperCase() : '';
    final l = lname.isNotEmpty ? lname[0].toUpperCase() : '';
    return '$n$l';
  }

  String get areasDisplay {
    if (areas == null || areas!.isEmpty) return 'No asignado';
    return areas!
        .map((a) {
          if (a is Map<String, dynamic>) return a['name'] as String? ?? '';
          return a.toString();
        })
        .where((s) => s.isNotEmpty)
        .join(' - ');
  }

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        lname: json['lname'] as String? ?? '',
        email: json['email'] as String? ?? '',
        photo: json['photo'] as String?,
        position: json['position'] as String?,
        phone: json['phone'] as String?,
        dni: json['dni'] as String?,
        areas: json['areas'] as List<dynamic>?,
        sede: json['sede'] is Map<String, dynamic>
            ? Sede.fromJson(json['sede'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        '_id': id,
        'name': name,
        'lname': lname,
        'email': email,
        if (photo != null) 'photo': photo,
        if (position != null) 'position': position,
        if (phone != null) 'phone': phone,
        if (dni != null) 'dni': dni,
        if (areas != null) 'areas': areas,
        if (sede != null) 'sede': sede!.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory User.fromJsonString(String jsonString) =>
      User.fromJson(jsonDecode(jsonString) as Map<String, dynamic>);
}
