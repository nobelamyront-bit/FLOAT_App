class FloatConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://jplqvwjhswrhlcboizfr.supabase.co',
  );

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_I5IOos6AJkwT8ID0a-Fe2w_xDSqyipZ',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  static const bool enableSandbox = bool.fromEnvironment(
    'ENABLE_SANDBOX',
    defaultValue: false,
  );
}
