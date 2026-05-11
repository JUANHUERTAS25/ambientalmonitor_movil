// ============================================================================
// CONSTANTES DE CONFIGURACIÓN
// ============================================================================
// ⚠️ IMPORTANTE: Reemplaza estos valores con los de tu proyecto Supabase

const String SUPABASE_URL = 'https://uilmukggyjgidhpadlqj.supabase.co';
const String SUPABASE_ANON_KEY = 'sb_publishable_Jk6J9fqCQZYD5QtZIQIADA_JTyTCMX_';

// ============================================================================
// Categorías Predefinidas
const List<String> CATEGORIAS = [
  'erosion',
  'contaminacion',
  'vegetacion',
  'agua',
  'fauna',
  'otro'
];

// ============================================================================
// Storage
const String STORAGE_BUCKET_NAME = 'ambientalmonitor';
const String STORAGE_IMAGES_PATH = 'images';

// ============================================================================
// Sincronización
const int SYNC_TIMEOUT_SECONDS = 30;
const int MAX_RETRIES = 3;
