import 'package:supabase_flutter/supabase_flutter.dart';

import 'services/notification_service.dart';

abstract interface class AuthService {
  Future<void> signIn({required String email, required String password});

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  });

  Future<void> signOut();
}

final class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client, this._notificationService);

  final SupabaseClient _client;
  final NotificationService _notificationService;

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim(), 'role': role},
    );
    return response.session != null;
  }

  @override
  Future<void> signOut() async {
    await _notificationService.unregisterCurrentToken();
    try {
      await _client.auth.signOut();
    } on Exception {
      _notificationService.resumeAfterFailedLogout();
      rethrow;
    }
  }
}

String authErrorMessage(AuthException error) {
  switch (error.code) {
    case 'invalid_credentials':
    case 'user_not_found':
      return 'Email atau password salah.';
    case 'email_not_confirmed':
      return 'Email belum dikonfirmasi. Periksa kotak masuk email.';
    case 'user_already_exists':
      return 'Email sudah terdaftar. Silakan masuk.';
    case 'weak_password':
      return 'Password terlalu lemah. Gunakan password yang lebih kuat.';
    default:
      return error.message.isEmpty
          ? 'Autentikasi gagal. Silakan coba lagi.'
          : error.message;
  }
}
