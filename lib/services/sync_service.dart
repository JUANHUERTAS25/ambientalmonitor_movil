// ============================================================================
// SERVICIO DE SINCRONIZACIÓN - SYNC SERVICE
// Maneja: Detección de conectividad, sincronización de registros offline
// ============================================================================

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:ambientalmonitor_app/services/local_db_service.dart';
import 'package:ambientalmonitor_app/services/supabase_service.dart';
import 'package:ambientalmonitor_app/models/registro_santurban.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  final LocalDbService _localDbService = LocalDbService();
  final SupabaseService _supabaseService = SupabaseService();
  final Connectivity _connectivity = Connectivity();

  bool _isSyncing = false;
  Function? _onSyncComplete;
  Function(String)? _onSyncError;

  factory SyncService() {
    return _instance;
  }

  SyncService._internal();

  // =========================================================================
  // GETTERS
  // =========================================================================

  bool get isSyncing => _isSyncing;

  // =========================================================================
  // INICIALIZACIÓN Y LISTENERS
  // =========================================================================

  /// Inicializar listener de conectividad
  void initializeConnectivityListener({
    required Function onSyncComplete,
    required Function(String) onSyncError,
  }) {
    _onSyncComplete = onSyncComplete;
    _onSyncError = onSyncError;

    // Escuchar cambios de conectividad
    _connectivity.onConnectivityChanged.listen((result) async {
      print('🔌 [SYNC] Cambio de conectividad detectado: $result');
      
      // Si hay conexión disponible, intentar sincronizar
      if (result != ConnectivityResult.none) {
        print('✅ [SYNC] Conexión disponible. Intentando sincronizar...');
        await syncPendingRegistros();
      } else {
        print('📱 [SYNC] Sin conexión. Esperando reconexión...');
      }
    });

    print('🔌 [SYNC] Listener de conectividad inicializado');
  }

  // =========================================================================
  // SINCRONIZACIÓN
  // =========================================================================

  /// Sincronizar todos los registros pendientes
  Future<bool> syncPendingRegistros() async {
    if (_isSyncing) {
      print('⚠️  [SYNC] Ya hay una sincronización en progreso');
      return false;
    }

    _isSyncing = true;

    try {
      print('🔄 [SYNC] Iniciando sincronización de registros pendientes...');

      // Obtener registros pendientes
      final pendingRegistros = await _localDbService.getPendingRegistros();
      print('📊 [SYNC] Encontrados ${pendingRegistros.length} registros pendientes');

      if (pendingRegistros.isEmpty) {
        print('✅ [SYNC] No hay registros pendientes. Sincronización completada');
        _isSyncing = false;
        _onSyncComplete?.call();
        return true;
      }

      // Sincronizar cada registro
      int successCount = 0;
      int errorCount = 0;

      for (int i = 0; i < pendingRegistros.length; i++) {
        final registro = pendingRegistros[i];
        print('🔄 [SYNC] Sincronizando registro ${i + 1}/${pendingRegistros.length}...');

        try {
          await _syncRegistro(registro);
          successCount++;
          print('✅ [SYNC] Registro ${i + 1} sincronizado correctamente');
        } catch (e) {
          errorCount++;
          print('❌ [SYNC] Error al sincronizar registro ${i + 1}: $e');
          await _localDbService.updateSyncStatus(registro.id ?? 0, 'error');
        }
      }

      // Resumen
      print('📊 [SYNC] Sincronización completada:');
      print('   ✅ Exitosos: $successCount');
      print('   ❌ Errores: $errorCount');

      _isSyncing = false;
      if (errorCount == 0) {
        _onSyncComplete?.call();
      } else {
        _onSyncError?.call('$errorCount registros fallaron en la sincronización');
      }

      return errorCount == 0;
    } catch (e) {
      print('❌ [SYNC] Error general en sincronización: $e');
      _isSyncing = false;
      _onSyncError?.call(e.toString());
      return false;
    }
  }

  /// Sincronizar un registro específico
  Future<void> _syncRegistro(RegistroSanturban registro) async {
    try {
      // Marcar como sincronizando
      if (registro.id != null) {
        await _localDbService.updateSyncStatus(registro.id!, 'syncing');
      }

      // 1. Subir imagen
      print('   📸 [SYNC] Subiendo imagen para registro ${registro.id}...');
      final imageUrl = await _supabaseService.uploadImage(
        registro.imagePath,
        registro.userId,
      );
      print('   ✅ [SYNC] Imagen subida: $imageUrl');

      // 2. Actualizar registro con URL
      final registroActualizado = registro.copyWith(
        imageUrl: imageUrl,
        syncStatus: 'synced',
      );

      // 3. Insertar en BD remota
      print('   💾 [SYNC] Guardando en Supabase...');
      await _supabaseService.insertRegistro(registroActualizado);
      print('   ✅ [SYNC] Guardado en Supabase');

      // 4. Actualizar estado en BD local
      if (registro.id != null) {
        await _localDbService.updateSyncStatus(registro.id!, 'synced');
        await _localDbService.updateImageUrl(registro.id!, imageUrl);
        print('   ✅ [SYNC] Estado actualizado a "synced" en BD local');
      }
    } catch (e) {
      print('   ❌ [SYNC] Error en _syncRegistro: $e');
      if (registro.id != null) {
        await _localDbService.updateSyncStatus(registro.id!, 'error');
      }
      rethrow;
    }
  }

  // =========================================================================
  // SINCRONIZACIÓN MANUAL (desde UI)
  // =========================================================================

  /// Forzar sincronización manual (llamado desde botón o menú)
  Future<bool> forceSyncNow() async {
    print('🔄 [SYNC] Sincronización manual forzada...');
    return await syncPendingRegistros();
  }

  // =========================================================================
  // UTILIDADES
  // =========================================================================

  /// Verificar si hay conexión
  Future<bool> hasConnection() async {
    try {
      final result = await _connectivity.checkConnectivity();
      return result != ConnectivityResult.none;
    } catch (e) {
      print('⚠️  [SYNC] Error al verificar conectividad: $e');
      return false;
    }
  }

  /// Obtener estado actual de sincronización
  Future<Map<String, dynamic>> getSyncStats() async {
    final stats = await _localDbService.getStats();
    return stats;
  }

  /// Obtener cantidad de registros pendientes
  Future<int> getPendingCount() async {
    return await _localDbService.countPendingRegistros();
  }
}
