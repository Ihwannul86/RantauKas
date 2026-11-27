import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  EnvConfig._();

  static String get supabaseUrl {
    final value = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    if (value.isEmpty) {
      throw StateError(
        'SUPABASE_URL belum diatur di dalam file .env. '
        'Silakan periksa konfigurasi environment Anda.',
      );
    }
    return value;
  }

  static String get supabaseAnonKey {
    final anonKey = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';
    if (anonKey.isNotEmpty) {
      return anonKey;
    }
    final publishableKey = dotenv.env['SUPABASE_PUBLISHABLE_KEY']?.trim() ?? '';
    if (publishableKey.isNotEmpty) {
      return publishableKey;
    }
    throw StateError(
      'SUPABASE_ANON_KEY (atau SUPABASE_PUBLISHABLE_KEY) belum diatur di dalam file .env. '
      'Silakan periksa konfigurasi environment Anda.',
    );
  }
}
