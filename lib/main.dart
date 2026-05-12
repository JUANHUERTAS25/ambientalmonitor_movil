// ============================================================================
// MAIN.DART - Punto de entrada de la aplicación
// ============================================================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/supabase_service.dart';
import 'services/local_db_service.dart';
import 'services/sync_service.dart';
import 'providers/capture_form_provider.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Inicializar BD local
  await LocalDbService().initialize();
  print('✅ [MAIN] BD local inicializada');
  
  // Inicializar Supabase
  await SupabaseService().initialize();
  print('✅ [MAIN] Supabase inicializado');
  
  // Inicializar SyncService con listeners
  final syncService = SyncService();
  syncService.initializeConnectivityListener(
    onSyncComplete: () {
      print('✅ [MAIN] Sincronización completada exitosamente');
    },
    onSyncError: (error) {
      print('❌ [MAIN] Error en sincronización: $error');
    },
  );
  print('✅ [MAIN] SyncService inicializado');

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Proveedor del servicio Supabase
        Provider<SupabaseService>(
          create: (_) => SupabaseService(),
        ),
        // Proveedor para mantener estado del formulario de captura
        ChangeNotifierProvider<CaptureFormProvider>(
          create: (_) => CaptureFormProvider(),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Monitoreo Ambiental',
        theme: ThemeData(
          primarySwatch: Colors.green,
          useMaterial3: true,
        ),
        home: const AuthWrapper(),
      ),
    );
  }
}

/// Widget que verifica si el usuario está autenticado
/// Si está autenticado → HomeScreen
/// Si no está autenticado → LoginScreen
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final supabaseService = Provider.of<SupabaseService>(context);

    // Escuchar cambios en el estado de autenticación
    return StreamBuilder(
      stream: supabaseService.authStateStream,
      builder: (context, snapshot) {
        // Esperando conexión
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Si hay usuario autenticado → HomeScreen
        if (supabaseService.isAuthenticated()) {
          return const HomeScreen();
        }

        // Si no hay usuario → LoginScreen
        return const LoginScreen();
      },
    );
  }
}
