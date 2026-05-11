// ============================================================================
// SERVICIO SUPABASE CENTRALIZADO
// Maneja: Auth, Upload de imágenes, Queries a BD
// ============================================================================

import 'dart:typed_data';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../constants/app_constants.dart';
import '../models/registro_santurban.dart';

class SupabaseService {
  // Singleton pattern
  static final SupabaseService _instance = SupabaseService._internal();
  late SupabaseClient _client;

  factory SupabaseService() {
    return _instance;
  }

  SupabaseService._internal();

  // =========================================================================
  // INICIALIZACIÓN
  // =========================================================================
  Future<void> initialize() async {
    await Supabase.initialize(
      url: SUPABASE_URL,
      anonKey: SUPABASE_ANON_KEY,
    );
    _client = Supabase.instance.client;
  }

  // =========================================================================
  // AUTENTICACIÓN
  // =========================================================================

  /// Login con email y password
  Future<AuthResponse> signIn(String email, String password) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return response;
    } catch (e) {
      throw Exception('Error al iniciar sesión: $e');
    }
  }

  /// Logout
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      throw Exception('Error al cerrar sesión: $e');
    }
  }

  /// Obtener usuario autenticado actual
  User? getCurrentUser() {
    try {
      return _client.auth.currentUser;
    } catch (e) {
      return null;
    }
  }

  /// Obtener ID del usuario autenticado
  String? getCurrentUserId() {
    return _client.auth.currentUser?.id;
  }

  /// Verificar si está autenticado
  bool isAuthenticated() {
    return _client.auth.currentUser != null;
  }

  // =========================================================================
  // CONECTIVIDAD
  // =========================================================================

  /// Verificar si hay conexión a Internet
  Future<bool> isOnline() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      final isOnline = connectivityResult != ConnectivityResult.none;
      print('🔌 [SUPABASE] isOnline() = $isOnline (resultado: $connectivityResult)');
      return isOnline;
    } catch (e) {
      print('⚠️  [SUPABASE] Error al verificar conectividad: $e');
      return false;
    }
  }

  // =========================================================================
  // STORAGE: Upload de Imágenes
  // =========================================================================

  /// Subir imagen a Supabase Storage y obtener URL pública
  /// 
  /// Parameters:
  /// - filePath: ruta local del archivo
  /// - userId: ID del usuario para organizar carpeta
  /// 
  /// Returns: URL pública de la imagen
  Future<String> uploadImage(String filePath, String userId) async {
    try {
      // Crear nombre único para el archivo
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '$timestamp-${DateTime.now().microsecond}.jpg';
      final remotePath = '$userId/$fileName';

      // Leer archivo local
      final file = await _readFileAsBytes(filePath);

      // Subir a Storage
      await _client.storage.from(STORAGE_BUCKET_NAME).uploadBinary(
            remotePath,
            file,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
          );

      // Obtener URL pública
      final publicUrl = _client.storage
          .from(STORAGE_BUCKET_NAME)
          .getPublicUrl(remotePath);

      return publicUrl;
    } catch (e) {
      throw Exception('Error al subir imagen: $e');
    }
  }

  /// Helper: Leer archivo como bytes
  Future<Uint8List> _readFileAsBytes(String filePath) async {
    try {
      final file = File(filePath);
      
      if (!await file.exists()) {
        throw Exception('El archivo no existe: $filePath');
      }

      final bytes = await file.readAsBytes();
      return Uint8List.fromList(bytes);
    } catch (e) {
      throw Exception('Error al leer archivo: $e');
    }
  }

  // =========================================================================
  // BD REMOTA: Operaciones CRUD
  // =========================================================================

  /// Insertar un nuevo registro en Supabase
  Future<Map<String, dynamic>> insertRegistro(
      RegistroSanturban registro) async {
    try {
      final response = await _client
          .from('registro_santurban')
          .insert(registro.toJson())
          .select();

      return response.first as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Error al insertar registro: $e');
    }
  }

  /// Obtener todos los registros del usuario actual
  Future<List<RegistroSanturban>> getRegistros({
    int limit = 100,
    int offset = 0,
  }) async {
    try {
      final userId = getCurrentUserId();
      if (userId == null) throw Exception('No hay usuario autenticado');

      final response = await _client
          .from('registro_santurban')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      return (response as List)
          .map((json) => RegistroSanturban.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Error al obtener registros: $e');
    }
  }

  /// Obtener un registro específico por ID
  Future<RegistroSanturban?> getRegistroById(int id) async {
    try {
      final response = await _client
          .from('registro_santurban')
          .select()
          .eq('id', id)
          .single();

      return RegistroSanturban.fromJson(response);
    } catch (e) {
      return null;
    }
  }

  /// Obtener registros por categoría
  Future<List<RegistroSanturban>> getRegistrosByCategoria(String categoria) async {
    try {
      final userId = getCurrentUserId();
      if (userId == null) throw Exception('No hay usuario autenticado');

      final response = await _client
          .from('registro_santurban')
          .select()
          .eq('user_id', userId)
          .eq('categoria', categoria)
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => RegistroSanturban.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Error al obtener registros por categoría: $e');
    }
  }

  // =========================================================================
  // UTILIDADES
  // =========================================================================

  /// Stream de autenticación (para escuchar cambios)
  Stream<AuthState> get authStateStream => _client.auth.onAuthStateChange;

  /// Obtener cliente Supabase (para acceso directo si es necesario)
  SupabaseClient get client => _client;
}
