// ============================================================================
// HOME SCREEN
// Pantalla principal con navegación
// ============================================================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/supabase_service.dart';
import '../services/sync_service.dart';
import 'capture_screen.dart';
import 'pending_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  late SyncService _syncService;

  // Pantallas disponibles
  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _syncService = SyncService();
    _screens = [
      const CaptureScreen(),
      const PendingScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final supabaseService = Provider.of<SupabaseService>(context);
    final user = supabaseService.getCurrentUser();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monitoreo Ambiental'),
        centerTitle: true,
        elevation: 2,
        backgroundColor: const Color(0xFF1B4332), // Verde Bosque Profundo
        iconTheme: const IconThemeData(color: Colors.white), // Íconos (como el sync) en blanco
        titleTextStyle: const TextStyle(
          color: Colors.white, // Texto en blanco
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        actionsIconTheme: const IconThemeData(color: Colors.white), // Ícono del menú popup en blanco
        actions: [
          // Indicador de sincronización
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Center(
              child: _syncService.isSyncing
                  ? Tooltip(
                      message: 'Sincronizando...',
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                          strokeWidth: 2,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          // Menú de usuario
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'logout') {
                // Mostrar confirmación
                showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    return AlertDialog(
                      title: const Text('Cerrar sesión'),
                      content: const Text('¿Estás seguro de que deseas cerrar sesión?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar'),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _handleLogout();
                          },
                          child: const Text('Cerrar sesión'),
                        ),
                      ],
                    );
                  },
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem<String>(
                value: 'profile',
                child: Row(
                  children: [
                    const Icon(Icons.person, size: 20),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Usuario', style: TextStyle(fontSize: 12)),
                        Text(
                          user?.email ?? 'No especificado',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 20),
                    SizedBox(width: 12),
                    Text('Cerrar sesión'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        backgroundColor: const Color(0xFF1B4332), // Verde Bosque Profundo
        selectedItemColor: Colors.white,          // Ícono activo resaltado
        unselectedItemColor: Colors.white60,      // Íconos inactivos apagados
        type: BottomNavigationBarType.fixed,      // Evita animaciones raras al cambiar
        elevation: 8,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.camera),
            label: 'Capturar',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.pending_actions),
            label: 'Pendientes',
          ),
        ],
      ),
    );
  }

  /// Manejar logout
  Future<void> _handleLogout() async {
    try {
      final supabaseService =
          Provider.of<SupabaseService>(context, listen: false);
      await supabaseService.signOut();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sesión cerrada')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cerrar sesión: $e')),
        );
      }
    }
  }
}
