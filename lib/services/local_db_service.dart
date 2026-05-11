// ============================================================================
// SERVICIO DE BASE DE DATOS LOCAL - SQFLITE
// Maneja: Tabla local de registros pendientes, CRUD, sincronización
// ============================================================================

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/registro_santurban.dart';

class LocalDbService {
  static final LocalDbService _instance = LocalDbService._internal();
  late Database _db;
  bool _initialized = false;

  factory LocalDbService() {
    return _instance;
  }

  LocalDbService._internal();

  // =========================================================================
  // INICIALIZACIÓN
  // =========================================================================

  /// Inicializar la base de datos
  Future<void> initialize() async {
    if (_initialized) return;

    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, 'ambientalmonitor.db');

    _db = await openDatabase(
      path,
      version: 1,
      onCreate: _createTables,
    );

    _initialized = true;
  }

  /// Crear tablas en la base de datos
  Future<void> _createTables(Database db, int version) async {
    // Tabla para registros pendientes de sincronización
    await db.execute('''
      CREATE TABLE registros_pendientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        latitud REAL NOT NULL,
        longitud REAL NOT NULL,
        altitud REAL NOT NULL,
        image_path TEXT NOT NULL,
        image_url TEXT,
        observacion TEXT NOT NULL,
        categoria TEXT NOT NULL,
        user_id TEXT NOT NULL,
        sync_status TEXT DEFAULT 'pending',
        created_at INTEGER DEFAULT 0,
        updated_at INTEGER DEFAULT 0
      )
    ''');

    // Crear índices para mejorar performance
    await db.execute('''
      CREATE INDEX idx_sync_status ON registros_pendientes(sync_status)
    ''');

    await db.execute('''
      CREATE INDEX idx_user_id ON registros_pendientes(user_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_created_at ON registros_pendientes(created_at DESC)
    ''');
  }

  // =========================================================================
  // CRUD: CREATE
  // =========================================================================

  /// Guardar un nuevo registro localmente
  /// Retorna el ID del registro insertado
  Future<int> saveRegistro(RegistroSanturban registro) async {
    try {
      final map = registro.toLocalMap();
      map['created_at'] = DateTime.now().millisecondsSinceEpoch;
      map['updated_at'] = DateTime.now().millisecondsSinceEpoch;

      final id = await _db.insert(
        'registros_pendientes',
        map,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      return id;
    } catch (e) {
      throw Exception('Error al guardar registro localmente: $e');
    }
  }

  // =========================================================================
  // CRUD: READ
  // =========================================================================

  /// Obtener todos los registros locales
  Future<List<RegistroSanturban>> getAllRegistros() async {
    try {
      final maps = await _db.query(
        'registros_pendientes',
        orderBy: 'created_at DESC',
      );

      return maps.map((map) => RegistroSanturban.fromLocalMap(map)).toList();
    } catch (e) {
      throw Exception('Error al obtener registros: $e');
    }
  }

  /// Obtener solo registros pendientes de sincronización
  Future<List<RegistroSanturban>> getPendingRegistros() async {
    try {
      final maps = await _db.query(
        'registros_pendientes',
        where: "sync_status = 'pending' OR sync_status = 'error'",
        orderBy: 'created_at ASC',
      );

      return maps.map((map) => RegistroSanturban.fromLocalMap(map)).toList();
    } catch (e) {
      throw Exception('Error al obtener registros pendientes: $e');
    }
  }

  /// Obtener registros por estado de sincronización
  Future<List<RegistroSanturban>> getRegistrosByStatus(String status) async {
    try {
      final maps = await _db.query(
        'registros_pendientes',
        where: 'sync_status = ?',
        whereArgs: [status],
        orderBy: 'created_at DESC',
      );

      return maps.map((map) => RegistroSanturban.fromLocalMap(map)).toList();
    } catch (e) {
      throw Exception('Error al obtener registros por estado: $e');
    }
  }

  /// Obtener un registro específico por ID local
  Future<RegistroSanturban?> getRegistroById(int id) async {
    try {
      final maps = await _db.query(
        'registros_pendientes',
        where: 'id = ?',
        whereArgs: [id],
      );

      if (maps.isEmpty) return null;

      return RegistroSanturban.fromLocalMap(maps.first);
    } catch (e) {
      return null;
    }
  }

  /// Contar registros pendientes
  Future<int> countPendingRegistros() async {
    try {
      final result = await _db.rawQuery(
        "SELECT COUNT(*) as count FROM registros_pendientes WHERE sync_status = 'pending' OR sync_status = 'error'",
      );

      return Sqflite.firstIntValue(result) ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // =========================================================================
  // CRUD: UPDATE
  // =========================================================================

  /// Actualizar un registro local
  Future<int> updateRegistro(RegistroSanturban registro) async {
    try {
      final map = registro.toLocalMap();
      map['updated_at'] = DateTime.now().millisecondsSinceEpoch;

      final count = await _db.update(
        'registros_pendientes',
        map,
        where: 'id = ?',
        whereArgs: [registro.id],
      );

      return count;
    } catch (e) {
      throw Exception('Error al actualizar registro: $e');
    }
  }

  /// Actualizar estado de sincronización
  Future<int> updateSyncStatus(int id, String newStatus) async {
    try {
      return await _db.update(
        'registros_pendientes',
        {
          'sync_status': newStatus,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw Exception('Error al actualizar estado: $e');
    }
  }

  /// Actualizar URL de imagen después de sincronizar
  Future<int> updateImageUrl(int id, String imageUrl) async {
    try {
      return await _db.update(
        'registros_pendientes',
        {
          'image_url': imageUrl,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw Exception('Error al actualizar URL de imagen: $e');
    }
  }

  // =========================================================================
  // CRUD: DELETE
  // =========================================================================

  /// Eliminar un registro local
  Future<int> deleteRegistro(int id) async {
    try {
      return await _db.delete(
        'registros_pendientes',
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw Exception('Error al eliminar registro: $e');
    }
  }

  /// Eliminar todos los registros sincronizados
  Future<int> deleteSyncedRegistros() async {
    try {
      return await _db.delete(
        'registros_pendientes',
        where: 'sync_status = ?',
        whereArgs: ['synced'],
      );
    } catch (e) {
      throw Exception('Error al eliminar registros sincronizados: $e');
    }
  }

  /// Limpiar toda la tabla (útil para testing)
  Future<int> clearAll() async {
    try {
      return await _db.delete('registros_pendientes');
    } catch (e) {
      throw Exception('Error al limpiar base de datos: $e');
    }
  }

  // =========================================================================
  // UTILIDADES
  // =========================================================================

  /// Cerrar conexión a BD
  Future<void> close() async {
    try {
      if (_initialized) {
        await _db.close();
        _initialized = false;
      }
    } catch (e) {
      throw Exception('Error al cerrar BD: $e');
    }
  }

  /// Obtener estadísticas de la BD
  Future<Map<String, dynamic>> getStats() async {
    try {
      final total = await _db.rawQuery(
        'SELECT COUNT(*) as count FROM registros_pendientes',
      );
      final pending = await countPendingRegistros();

      return {
        'total': Sqflite.firstIntValue(total) ?? 0,
        'pending': pending,
        'synced': (Sqflite.firstIntValue(total) ?? 0) - pending,
      };
    } catch (e) {
      return {'total': 0, 'pending': 0, 'synced': 0};
    }
  }
}
