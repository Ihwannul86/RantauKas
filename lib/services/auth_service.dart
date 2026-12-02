import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _client;

  AuthService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  User? get currentUser => _client.auth.currentUser;

  Session? get currentSession => _client.auth.currentSession;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      throw AuthFailure(mapAuthError(e));
    }
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String username,
  }) async {
    try {
      return await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'username': username.trim(),
        },
      );
    } catch (e) {
      throw AuthFailure(mapAuthError(e));
    }
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } catch (e) {
      throw AuthFailure(mapAuthError(e));
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      throw AuthFailure(mapAuthError(e));
    }
  }

  static String mapAuthError(Object error) {
    if (error is AuthFailure) {
      return error.message;
    }
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return 'Email atau kata sandi yang Anda masukkan salah.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Email Anda belum dikonfirmasi. Silakan cek kotak masuk atau folder spam email Anda.';
      }
      if (msg.contains('user already registered') ||
          msg.contains('already been registered')) {
        return 'Email ini sudah terdaftar. Silakan masuk menggunakan akun Anda.';
      }
      if (msg.contains('password should be at least')) {
        return 'Kata sandi minimal harus terdiri dari 6 karakter.';
      }
      if (msg.contains('unable to validate email address') ||
          msg.contains('invalid format')) {
        return 'Format alamat email tidak valid.';
      }
      if (msg.contains('rate limit') || msg.contains('too many requests')) {
        return 'Terlalu banyak percobaan. Silakan tunggu beberapa saat lalu coba lagi.';
      }
      if (msg.contains('network') || msg.contains('socket')) {
        return 'Gagal terhubung ke server. Periksa koneksi internet Anda.';
      }
      return 'Gagal memproses autentikasi: ${error.message}';
    }

    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') ||
        raw.contains('failed host lookup') ||
        raw.contains('clientexception')) {
      return 'Tidak dapat terhubung ke internet. Periksa jaringan Anda lalu coba kembali.';
    }
    return 'Terjadi kesalahan saat memproses akun. Silakan coba lagi.';
  }
}

class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => message;
}
