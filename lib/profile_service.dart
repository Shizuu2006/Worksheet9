import 'package:supabase_flutter/supabase_flutter.dart';

class Profile {
  const Profile({required this.id, required this.name, required this.role});

  final String id;
  final String name;
  final String role;

  factory Profile.fromMap(Map<String, dynamic> data) {
    final id = data['id'];
    final name = data['name'];
    final role = data['role'];
    if (id is! String || name is! String || role is! String) {
      throw const FormatException('Data profil Supabase tidak valid.');
    }
    return Profile(id: id, name: name, role: role);
  }
}

abstract interface class ProfileService {
  Future<Profile> getCurrentProfile();
}

final class SupabaseProfileService implements ProfileService {
  SupabaseProfileService(this._client);

  final SupabaseClient _client;

  @override
  Future<Profile> getCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Tidak ada user yang sedang login.');
    }

    final data = await _client
        .from('profiles')
        .select('id, name, role')
        .eq('id', user.id)
        .single();
    return Profile.fromMap(data);
  }
}
