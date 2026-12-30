import 'package:supabase_flutter/supabase_flutter.dart';

class Kos {
  const Kos({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    required this.price,
    required this.createdAt,
  });

  final String id;
  final String ownerId;
  final String name;
  final String address;
  final num price;
  final DateTime createdAt;

  factory Kos.fromMap(Map<String, dynamic> data) {
    final id = data['id'];
    final ownerId = data['owner_id'];
    final name = data['name'];
    final address = data['address'];
    final price = data['price'];
    final createdAt = data['created_at'];

    if (id is! String ||
        ownerId is! String ||
        name is! String ||
        address is! String ||
        price is! num ||
        createdAt is! String) {
      throw const FormatException('Data kos Supabase tidak valid.');
    }

    return Kos(
      id: id,
      ownerId: ownerId,
      name: name,
      address: address,
      price: price,
      createdAt: DateTime.parse(createdAt),
    );
  }
}

class KosService {
  KosService(this._client);

  final SupabaseClient _client;

  Future<List<Kos>> getKosList() async {
    final rows = await _client
        .from('kos')
        .select()
        .order('created_at', ascending: false);
    return rows.map((row) => Kos.fromMap(row)).toList(growable: false);
  }

  Future<List<Kos>> getMyKos() async {
    final userId = _currentUserId;
    final rows = await _client
        .from('kos')
        .select()
        .eq('owner_id', userId)
        .order('created_at', ascending: false);
    return rows.map((row) => Kos.fromMap(row)).toList(growable: false);
  }

  Future<Kos?> getKosById(String id) async {
    final row = await _client.from('kos').select().eq('id', id).maybeSingle();
    return row == null ? null : Kos.fromMap(row);
  }

  Future<Kos> createKos({
    required String name,
    required String address,
    required num price,
  }) async {
    final row = await _client
        .from('kos')
        .insert({
          'name': name.trim(),
          'address': address.trim(),
          'price': price,
        })
        .select()
        .single();
    return Kos.fromMap(row);
  }

  Future<bool> updateKos({
    required String id,
    required String name,
    required String address,
    required num price,
  }) async {
    final row = await _client
        .from('kos')
        .update({
          'name': name.trim(),
          'address': address.trim(),
          'price': price,
        })
        .eq('id', id)
        .select('id')
        .maybeSingle();
    return row != null;
  }

  Future<bool> deleteKos(String id) async {
    final row = await _client
        .from('kos')
        .delete()
        .eq('id', id)
        .select('id')
        .maybeSingle();
    return row != null;
  }

  String get _currentUserId {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Login diperlukan untuk mengakses kos.');
    }
    return userId;
  }
}
