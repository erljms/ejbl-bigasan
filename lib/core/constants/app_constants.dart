class AppConstants {
  static const String appName = 'EJBL BIGASAN';
  static const String appSubtitle = 'Integrated FIFO & Bookkeeping System';
  static const String storeAddress = 'Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal, 1860';
  static const String appVersion = '1.0.0';
  
  static const double standardSackWeightKg = 25.0;

  // Supabase Config (Can be set via --dart-define or defaults for development)
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ejbl-bigasan.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'public-anon-key-placeholder',
  );
}
