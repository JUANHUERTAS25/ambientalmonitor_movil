// ============================================================================
// MODELO: RegistroSanturban
// Representa un registro de monitoreo ambiental
// ============================================================================

class RegistroSanturban {
  // Campos principales
  int? id;                    // null si aún no está en Supabase
  DateTime? createdAt;
  double latitud;
  double longitud;
  double altitud;
  String imagePath;           // Ruta local de la imagen
  String? imageUrl;           // URL pública después de sincronizar
  String observacion;
  String categoria;           // Una de: erosion, contaminacion, vegetacion, agua, fauna, otro
  String userId;
  
  // Estado local
  String syncStatus;          // pending, syncing, synced, error

  RegistroSanturban({
    this.id,
    this.createdAt,
    required this.latitud,
    required this.longitud,
    required this.altitud,
    required this.imagePath,
    this.imageUrl,
    required this.observacion,
    required this.categoria,
    required this.userId,
    this.syncStatus = 'pending',
  });

  // =========================================================================
  // SERIALIZACIÓN: Dart Object → JSON (para guardar en Supabase)
  // =========================================================================
  Map<String, dynamic> toJson() {
    return {
      'latitud': latitud,
      'longitud': longitud,
      'altitud': altitud,
      'image_url': imageUrl,
      'observacion': observacion,
      'categoria': categoria,
      'user_id': userId,
    };
  }

  // =========================================================================
  // DESERIALIZACIÓN: JSON → Dart Object (desde Supabase)
  // =========================================================================
  factory RegistroSanturban.fromJson(Map<String, dynamic> json) {
    return RegistroSanturban(
      id: json['id'] as int?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
      latitud: (json['latitud'] as num).toDouble(),
      longitud: (json['longitud'] as num).toDouble(),
      altitud: (json['altitud'] as num).toDouble(),
      imagePath: '', // No viene en JSON de Supabase
      imageUrl: json['image_url'] as String?,
      observacion: json['observacion'] as String,
      categoria: json['categoria'] as String,
      userId: json['user_id'] as String,
      syncStatus: 'synced',
    );
  }

  // =========================================================================
  // PARA BD LOCAL: Convertir a Map (sqflite)
  // =========================================================================
  Map<String, dynamic> toLocalMap() {
    return {
      'id': id,
      'latitud': latitud,
      'longitud': longitud,
      'altitud': altitud,
      'image_path': imagePath,
      'image_url': imageUrl,
      'observacion': observacion,
      'categoria': categoria,
      'user_id': userId,
      'sync_status': syncStatus,
      'created_at': createdAt?.millisecondsSinceEpoch,
    };
  }

  // =========================================================================
  // DESDE BD LOCAL: Map → Object (sqflite)
  // =========================================================================
  factory RegistroSanturban.fromLocalMap(Map<String, dynamic> map) {
    return RegistroSanturban(
      id: map['id'] as int?,
      createdAt: map['created_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int)
          : DateTime.now(),
      latitud: (map['latitud'] as num).toDouble(),
      longitud: (map['longitud'] as num).toDouble(),
      altitud: (map['altitud'] as num).toDouble(),
      imagePath: map['image_path'] as String,
      imageUrl: map['image_url'] as String?,
      observacion: map['observacion'] as String,
      categoria: map['categoria'] as String,
      userId: map['user_id'] as String,
      syncStatus: map['sync_status'] as String? ?? 'pending',
    );
  }

  // =========================================================================
  // COPY WITH: Crear copia con algunos campos modificados
  // =========================================================================
  RegistroSanturban copyWith({
    int? id,
    DateTime? createdAt,
    double? latitud,
    double? longitud,
    double? altitud,
    String? imagePath,
    String? imageUrl,
    String? observacion,
    String? categoria,
    String? userId,
    String? syncStatus,
  }) {
    return RegistroSanturban(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      latitud: latitud ?? this.latitud,
      longitud: longitud ?? this.longitud,
      altitud: altitud ?? this.altitud,
      imagePath: imagePath ?? this.imagePath,
      imageUrl: imageUrl ?? this.imageUrl,
      observacion: observacion ?? this.observacion,
      categoria: categoria ?? this.categoria,
      userId: userId ?? this.userId,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  // =========================================================================
  // UTILIDAD: Convertir a String legible
  // =========================================================================
  @override
  String toString() {
    return 'RegistroSanturban(id: $id, categoria: $categoria, syncStatus: $syncStatus, '
        'latitud: $latitud, longitud: $longitud)';
  }
}
