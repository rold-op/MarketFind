import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'env_config.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static Future<void> initialize() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Fallback if .env is not bundled (e.g., Flutter Web)
    }

    final envUrl = dotenv.isInitialized
        ? (dotenv.maybeGet('SUPABASE_URL')?.trim() ?? '')
        : '';
    final envAnonKey = dotenv.isInitialized
        ? (dotenv.maybeGet('SUPABASE_ANON_KEY')?.trim() ?? '')
        : '';

    final url = envUrl.isNotEmpty ? envUrl : EnvConfig.supabaseUrl.trim();
    final anonKey =
        envAnonKey.isNotEmpty ? envAnonKey : EnvConfig.supabaseAnonKey.trim();

    if (url.isEmpty || anonKey.isEmpty) {
      throw StateError(
        'Missing SUPABASE_URL or SUPABASE_ANON_KEY. Add them to .env or env_config.dart.',
      );
    }

    await Supabase.initialize(
      url: url,
      publishableKey: anonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}
