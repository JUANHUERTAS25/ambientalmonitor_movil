// ============================================================================
// PENDING SCREEN - FASE 4
// Pantalla para ver registros pendientes de sincronización
// Funcionalidad: Lista, estadísticas, sincronización manual, eliminar
// ============================================================================

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/local_db_service.dart';
import '../services/sync_service.dart';
import '../models/registro_santurban.dart';
import 'dart:io';

class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key});

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  late LocalDbService _localDbService;
  late SyncService _syncService;
  
  List<RegistroSanturban> _registros = [];
  Map<String, dynamic> _stats = {'total': 0, 'pending': 0, 'synced': 0};
  bool _isLoading = true;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _localDbService = LocalDbService();
    _syncService = SyncService();
    _loadData();
  }

  /// Cargar datos de registros
  Future<void> _loadData() async {
    try {
      setState(() => _isLoading = true);
      
      // Obtener registros y estadísticas
      final registros = await _localDbService.getAllRegistros();
      final stats = await _localDbService.getStats();
      
      if (mounted) {
        setState(() {
          _registros = registros;
          _stats = stats;
          _isLoading = false;
        });
      }
      
      print('✅ [PENDING] Datos cargados: ${registros.length} registros');
    } catch (e) {
      print('❌ [PENDING] Error al cargar datos: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showError('Error al cargar registros: $e');
      }
    }
  }

  /// Sincronizar registros pendientes
  Future<void> _syncRegistros() async {
    if (_isSyncing) return;
    
    setState(() => _isSyncing = true);
    
    try {
      print('🔄 [PENDING] Iniciando sincronización manual...');
      final success = await _syncService.syncPendingRegistros();
      
      // Recargar datos
      await _loadData();
      
      if (success) {
        _showSuccess('✅ Todos los registros sincronizados correctamente');
      } else {
        _showError('⚠️ Algunos registros fallaron en la sincronización');
      }
    } catch (e) {
      print('❌ [PENDING] Error en sincronización: $e');
      _showError('Error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  /// Eliminar un registro local
  Future<void> _deleteRegistro(int id) async {
    try {
      await _localDbService.deleteRegistro(id);
      await _loadData();
      _showSuccess('Registro eliminado');
    } catch (e) {
      _showError('Error al eliminar: $e');
    }
  }

  /// Mostrar diálogo de confirmación para eliminar
  void _showDeleteDialog(RegistroSanturban registro) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar registro'),
        content: const Text('¿Estás seguro que deseas eliminar este registro local?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              if (registro.id != null) {
                _deleteRegistro(registro.id!);
              }
            },
            child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showSuccess(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Registros Pendientes'),
          elevation: 0,
          backgroundColor: Colors.orange.shade600,
          foregroundColor: Colors.white,
          actions: [
            // Botón de sincronización manual
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Center(
                child: _isSyncing
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                          strokeWidth: 2,
                        ),
                      )
                    : Tooltip(
                        message: 'Sincronizar ahora',
                        child: GestureDetector(
                          onTap: _syncRegistros,
                          child: const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: Icon(Icons.cloud_upload),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _registros.isEmpty
                ? _buildEmptyState()
                : Column(
                    children: [
                      // Estadísticas
                      _buildStatsCard(),
                      // Lista de registros
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.all(8),
                          itemCount: _registros.length,
                          itemBuilder: (context, index) {
                            return _buildRegistroCard(_registros[index]);
                          },
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  /// Widget de estado vacío
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.cloud_done,
            size: 80,
            color: Colors.green.shade600,
          ),
          const SizedBox(height: 24),
          Text(
            '¡Todo Sincronizado!',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 16),
          Text(
            'No hay registros pendientes de sincronización.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey,
                ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh),
            label: const Text('Recargar'),
          ),
        ],
      ),
    );
  }

  /// Card con estadísticas
  Widget _buildStatsCard() {
    final pending = _stats['pending'] ?? 0;
    final synced = _stats['synced'] ?? 0;
    final total = _stats['total'] ?? 0;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange.shade300, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            'Estado de Sincronización',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('Total', total, Colors.blue),
              _buildStatItem('⏳ Pendientes', pending, Colors.orange),
              _buildStatItem('✅ Sincronizados', synced, Colors.green),
            ],
          ),
          if (pending > 0) ...[
            const SizedBox(height: 16),
            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total > 0 ? synced / total : 1.0,
                minHeight: 8,
                backgroundColor: Colors.orange.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Colors.green.shade600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Progreso: ${((synced / total) * 100).toStringAsFixed(0)}%',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isSyncing ? null : _syncRegistros,
              icon: _isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.cloud_upload),
              label: _isSyncing
                  ? const Text('Sincronizando...')
                  : const Text('Sincronizar Ahora'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Widget para mostrar estadística individual
  Widget _buildStatItem(String label, int value, Color color) {
    return Column(
      children: [
        Text(
          '$value',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey,
              ),
        ),
      ],
    );
  }

  /// Card para cada registro
  Widget _buildRegistroCard(RegistroSanturban registro) {
    final syncStatus = registro.syncStatus ?? 'pending';
    final statusColor = _getSyncStatusColor(syncStatus);
    final statusIcon = _getSyncStatusIcon(syncStatus);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Encabezado con estado
            Row(
              children: [
                // Thumbnail de imagen
                _buildImageThumbnail(registro.imagePath),
                const SizedBox(width: 12),
                // Info del registro
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${registro.categoria}',
                        style:
                            Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.location_on,
                              size: 14, color: Colors.grey.shade600),
                          const SizedBox(width: 4),
                          Text(
                            '${registro.latitud?.toStringAsFixed(4)}, ${registro.longitud?.toStringAsFixed(4)}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.grey,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Estado de sincronización
                      Row(
                        children: [
                          Icon(
                            statusIcon,
                            size: 14,
                            color: statusColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _getSyncStatusLabel(syncStatus),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: statusColor,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Botón de eliminar
                PopupMenuButton<String>(
                  onSelected: (String result) {
                    if (result == 'delete') {
                      _showDeleteDialog(registro);
                    }
                  },
                  itemBuilder: (BuildContext context) =>
                      <PopupMenuEntry<String>>[
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Text('Eliminar'),
                    ),
                  ],
                  icon: const Icon(Icons.more_vert),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Observación
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                registro.observacion ?? '',
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Thumbnail de imagen
  Widget _buildImageThumbnail(String? imagePath) {
    if (imagePath == null) {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Center(
          child: Icon(Icons.image_not_supported),
        ),
      );
    }

    try {
      final file = File(imagePath);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.file(
            file,
            width: 60,
            height: 60,
            fit: BoxFit.cover,
          ),
        );
      }
    } catch (e) {
      print('Error loading image: $e');
    }

    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Center(
        child: Icon(Icons.broken_image),
      ),
    );
  }

  /// Obtener color según estado de sincronización
  Color _getSyncStatusColor(String status) {
    switch (status) {
      case 'synced':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'syncing':
        return Colors.blue;
      case 'error':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Obtener ícono según estado de sincronización
  IconData _getSyncStatusIcon(String status) {
    switch (status) {
      case 'synced':
        return Icons.cloud_done;
      case 'pending':
        return Icons.cloud_queue;
      case 'syncing':
        return Icons.cloud_upload;
      case 'error':
        return Icons.error;
      default:
        return Icons.help;
    }
  }

  /// Obtener etiqueta según estado de sincronización
  String _getSyncStatusLabel(String status) {
    switch (status) {
      case 'synced':
        return 'Sincronizado';
      case 'pending':
        return 'Pendiente';
      case 'syncing':
        return 'Sincronizando...';
      case 'error':
        return 'Error';
      default:
        return status;
    }
  }
}
