// ============================================================================
// CAPTURE SCREEN - PANTALLA DE CAPTURA DE REGISTROS
// Captura de fotos, ubicación automática, categorías y observaciones
// Usa Provider para mantener estado entre cambios de pantalla
// ============================================================================

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import '../services/supabase_service.dart';
import '../services/local_db_service.dart';
import '../models/registro_santurban.dart';
import '../constants/app_constants.dart';
import '../providers/capture_form_provider.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({Key? key}) : super(key: key);

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  // Controllers
  late TextEditingController _observacionController;

  // Services
  late SupabaseService _supabaseService;
  late LocalDbService _localDbService;

  @override
  void initState() {
    super.initState();
    _supabaseService = Provider.of<SupabaseService>(context, listen: false);
    _localDbService = LocalDbService();
    _initializeLocalDb();
    _initializeController();
  }

  /// Inicializar BD local
  Future<void> _initializeLocalDb() async {
    try {
      await _localDbService.initialize();
    } catch (e) {
      _showError('Error al inicializar BD local: $e');
    }
  }

  /// Inicializar controlador de observación
  void _initializeController() {
    final formProvider = Provider.of<CaptureFormProvider>(context, listen: false);
    _observacionController = TextEditingController(text: formProvider.observacion);
    
    // Escuchar cambios en el controlador
    _observacionController.addListener(() {
      formProvider.setObservacion(_observacionController.text);
    });
  }

  @override
  void dispose() {
    _observacionController.dispose();
    super.dispose();
  }

  // =========================================================================
  // CAPTURA DE FOTO
  // =========================================================================

  /// Abrir cámara y tomar foto
  Future<void> _takePicture() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.camera);

      if (image != null && mounted) {
        final formProvider = Provider.of<CaptureFormProvider>(context, listen: false);
        formProvider.setCapturedImage(File(image.path));

        // Obtener ubicación automáticamente
        await _getLocation();
      }
    } catch (e) {
      if (mounted) {
        _showError('Error al tomar foto: $e');
      }
    }
  }

  // =========================================================================
  // GEOLOCALIZACIÓN
  // =========================================================================

  /// Obtener ubicación actual (latitud, longitud, altitud)
  Future<void> _getLocation() async {
    try {
      final formProvider = Provider.of<CaptureFormProvider>(context, listen: false);
      formProvider.setIsCapturingLocation(true);

      // Solicitar permisos
      LocationPermission permission = await Geolocator.checkPermission();
      
      if (permission == LocationPermission.denied) {
        // Los permisos nunca fueron solicitados
        permission = await Geolocator.requestPermission();
      }

      // Verificar resultado de permisos
      if (permission == LocationPermission.deniedForever) {
        // Permisos negados permanentemente
        _showError(
          'Permisos de ubicación negados permanentemente. '
          'Abre Configuración > Aplicaciones > Monitoreo Ambiental > Permisos > Ubicación',
        );
        formProvider.setIsCapturingLocation(false);
        return;
      } else if (permission == LocationPermission.denied) {
        // Usuario negó los permisos en esta ocasión
        _showError('Permisos de ubicación rechazados. Intenta de nuevo.');
        formProvider.setIsCapturingLocation(false);
        return;
      }

      // Si llegamos aquí, tenemos permisos
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 15),
      );

      formProvider.setCurrentPosition(position);
      formProvider.setIsCapturingLocation(false);

      _showSuccess(
        'Ubicación capturada: ${position.latitude.toStringAsFixed(4)}, '
        '${position.longitude.toStringAsFixed(4)}, '
        '${position.altitude.toStringAsFixed(0)}m',
      );
    } catch (e) {
      if (mounted) {
        final formProvider = Provider.of<CaptureFormProvider>(context, listen: false);
        formProvider.setIsCapturingLocation(false);
        _showError('Error al capturar ubicación: $e');
      }
    }
  }

  // =========================================================================
  // GUARDAR REGISTRO
  // =========================================================================

  /// Guardar registro (online u offline según conectividad)
  Future<void> _saveRegistro() async {
    final formProvider = Provider.of<CaptureFormProvider>(context, listen: false);

    // Validar campos
    if (formProvider.capturedImage == null) {
      _showError('Por favor captura una foto');
      return;
    }
    if (formProvider.currentPosition == null) {
      _showError('Por favor captura la ubicación');
      return;
    }
    if (formProvider.selectedCategoria == null) {
      _showError('Por favor selecciona una categoría');
      return;
    }
    if (formProvider.observacion.isEmpty) {
      _showError('Por favor escribe una observación');
      return;
    }

    formProvider.setIsSaving(true);

    try {
      final userId = _supabaseService.getCurrentUserId();
      if (userId == null) {
        throw Exception('No hay usuario autenticado');
      }

      // Crear registro
      final registro = RegistroSanturban(
        latitud: formProvider.currentPosition!.latitude,
        longitud: formProvider.currentPosition!.longitude,
        altitud: formProvider.currentPosition!.altitude,
        imagePath: formProvider.capturedImage!.path,
        observacion: formProvider.observacion,
        categoria: formProvider.selectedCategoria!,
        userId: userId,
        syncStatus: 'pending',
      );

      // Verificar conectividad
      bool isOnline = await _supabaseService.isOnline();

      if (isOnline) {
        // OPCIÓN 1: Online - Sincronizar inmediatamente
        await _saveAndSyncOnline(registro);
        // Limpiar formulario
        formProvider.clearForm();
        _observacionController.clear();
        _showSuccess('✅ Registro guardado y sincronizado en línea');
      } else {
        // OPCIÓN 2: Offline - Guardar localmente
        await _saveLocally(registro);
        // Limpiar formulario
        formProvider.clearForm();
        _observacionController.clear();
        _showSuccess('📱 Estás en modo offline. Las imágenes se subirán cuando recuperes conexión');
      }

    } catch (e) {
      _showError('Error al guardar: $e');
    } finally {
      if (mounted) {
        formProvider.setIsSaving(false);
      }
    }
  }

  /// Guardar y sincronizar online
  Future<void> _saveAndSyncOnline(RegistroSanturban registro) async {
    try {
      // Subir imagen a Storage
      final imageUrl = await _supabaseService.uploadImage(
        registro.imagePath,
        registro.userId,
      );

      // Actualizar registro con URL
      registro = registro.copyWith(
        imageUrl: imageUrl,
        syncStatus: 'synced',
      );

      // Insertar en BD remota
      await _supabaseService.insertRegistro(registro);
    } catch (e) {
      // Si falla online, guardar localmente para sincronizar después
      registro = registro.copyWith(syncStatus: 'error');
      await _localDbService.saveRegistro(registro);
      throw Exception('Guardado localmente para sincronizar después: $e');
    }
  }

  /// Guardar localmente (offline)
  Future<void> _saveLocally(RegistroSanturban registro) async {
    try {
      print('📱 [OFFLINE] Intentando guardar registro localmente...');
      final id = await _localDbService.saveRegistro(registro);
      print('✅ [OFFLINE] Registro guardado en sqflite con ID: $id');
      
      // Verificar que se guardó
      final saved = await _localDbService.getRegistroById(id);
      if (saved != null) {
        print('✅ [OFFLINE] Verificado: registro guardado correctamente en BD local');
        print('   - Latitud: ${saved.latitud}');
        print('   - Longitud: ${saved.longitud}');
        print('   - Categoría: ${saved.categoria}');
        print('   - Estado: ${saved.syncStatus}');
      } else {
        print('❌ [OFFLINE] Error: no se pudo verificar el registro guardado');
      }
    } catch (e) {
      print('❌ [OFFLINE] Error al guardar localmente: $e');
      rethrow;
    }
  }

  // =========================================================================
  // UTILIDADES UI
  // =========================================================================

  void _showError(String message) {
    final formProvider = Provider.of<CaptureFormProvider>(context, listen: false);
    formProvider.setErrorMessage(message);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showSuccess(String message) {
    final formProvider = Provider.of<CaptureFormProvider>(context, listen: false);
    formProvider.setSuccessMessage(message);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CaptureFormProvider>(
      builder: (context, formProvider, child) {
        return Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),

                // Título
                Text(
                  'Captura de Registro',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),

                // Resumen de estado
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Estado: ${formProvider.getFormSummary()}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.blue.shade700,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ===== FOTO =====
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '📷 Foto',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        const SizedBox(height: 12),

                        // Preview o placeholder
                        if (formProvider.capturedImage != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              formProvider.capturedImage!,
                              height: 200,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Container(
                            height: 200,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.image_not_supported,
                                    size: 60,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Sin foto',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),

                        // Botón capturar foto
                        ElevatedButton.icon(
                          onPressed: formProvider.isSaving ? null : _takePicture,
                          icon: const Icon(Icons.camera),
                          label: const Text('Tomar Foto'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFA0522D),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ===== UBICACIÓN =====
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '📍 Ubicación',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        const SizedBox(height: 12),

                        if (formProvider.isCapturingLocation)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16.0),
                            child: CircularProgressIndicator(),
                          )
                        else if (formProvider.currentPosition != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '✅ Ubicación capturada:',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildLocationInfo(
                                'Latitud',
                                formProvider.currentPosition!.latitude
                                    .toStringAsFixed(6),
                              ),
                              _buildLocationInfo(
                                'Longitud',
                                formProvider.currentPosition!.longitude
                                    .toStringAsFixed(6),
                              ),
                              _buildLocationInfo(
                                'Altitud',
                                '${formProvider.currentPosition!.altitude.toStringAsFixed(1)} m',
                              ),
                            ],
                          )
                        else
                          Text(
                            '⏳ Pendiente de captura',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        const SizedBox(height: 12),

                        // Botón capturar
                        ElevatedButton.icon(
                          onPressed: formProvider.isSaving
                              ? null
                              : _getLocation,
                          icon: const Icon(Icons.my_location),
                          label: const Text('Capturar Ubicación'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFA0522D),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ===== CATEGORÍA =====
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '📂 Categoría',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: formProvider.selectedCategoria,
                          items: CATEGORIAS.map((categoria) {
                            return DropdownMenuItem(
                              value: categoria,
                              child: Text(_getCategorialabel(categoria)),
                            );
                          }).toList(),
                          onChanged: formProvider.isSaving
                              ? null
                              : (value) {
                                  formProvider.setSelectedCategoria(value);
                                },
                          decoration: InputDecoration(
                            hintText: 'Selecciona una categoría',
                            enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFF1B4332), width: 1.5), // Verde Bosque Profundo
                            ),
                           // Borde activo (cuando el usuario hace tap para abrir la lista)
                            focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFA0522D), width: 2), // Marrón Frailejón
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ===== OBSERVACIÓN =====
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '📝 Observación',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: _observacionController,
                          maxLines: 4,
                          enabled: !formProvider.isSaving,
                          decoration: InputDecoration(
                            hintText: 'Describe lo que observas...',
                            filled: true,
                            fillColor: const Color(0xFFE9EDC9).withOpacity(0.4),
                            border: OutlineInputBorder(                              
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Color(0xFF1B4332), width: 2), // Verde Bosque Profundo
                              ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // ===== BOTONES DE ACCIÓN =====
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: formProvider.isSaving
                            ? null
                            : () {
                                formProvider.clearForm();
                                _observacionController.clear();
                              },
                        icon: const Icon(Icons.clear),
                        label: const Text('Limpiar'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1B4332), // 🟢 Cambia el color de la letra y el ícono
                          side: const BorderSide(color: Color(0xFF1B4332)), // 🟢 Cambia el color de la línea del borde
                          padding: const EdgeInsets.symmetric(vertical: 12), // Mantiene el tamaño equilibrado
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: formProvider.isSaving ? null : _saveRegistro,
                        icon: formProvider.isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                ),
                              )
                            : const Icon(Icons.save),
                        label: const Text('Guardar'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFA0522D),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Widget helper para mostrar información de ubicación
  Widget _buildLocationInfo(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontFamily: 'monospace')),
        ],
      ),
    );
  }

  /// Obtener label legible de categoría
  String _getCategorialabel(String categoria) {
    final labels = {
      'erosion': '🏜️ Erosión',
      'contaminacion': '☠️ Contaminación',
      'vegetacion': '🌿 Vegetación',
      'agua': '💧 Agua',
      'fauna': '🦅 Fauna',
      'otro': '❓ Otro',
    };
    return labels[categoria] ?? categoria;
  }
}
