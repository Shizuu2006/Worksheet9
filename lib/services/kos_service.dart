import 'package:supabase_flutter/supabase_flutter.dart';

class KosSecurityTestResult {
  const KosSecurityTestResult({
    required this.updateDenied,
    required this.deleteDenied,
    required this.insertDenied,
    this.unauthorizedInsertId,
  });

  final bool updateDenied;
  final bool deleteDenied;
  final bool insertDenied;
  final String? unauthorizedInsertId;

  bool get passed => updateDenied && deleteDenied && insertDenied;
}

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

  Future<KosSecurityTestResult> securityTest({
    required String userAKosId,
    required String userAId,
  }) async {
    final userBId = _currentUserId;
    if (userBId == userAId) {
      throw ArgumentError('Login sebagai User B untuk menjalankan tes ini.');
    }

    final userBProfile = await _client
        .from('profiles')
        .select('role')
        .eq('id', userBId)
        .single();
    if (userBProfile['role'] != 'owner') {
      throw StateError('User B harus memiliki role owner.');
    }

    final fixture = await _client
        .from('kos')
        .select('id, owner_id, name')
        .eq('id', userAKosId)
        .maybeSingle();
    if (fixture == null ||
        fixture['owner_id'] != userAId ||
        fixture['name'] is! String ||
        !(fixture['name'] as String).startsWith('[RLS TEST]')) {
      throw ArgumentError(
        'Gunakan kos fixture [RLS TEST] milik User A, bukan data asli.',
      );
    }

    final updatedRow = await _client
        .from('kos')
        .update({'name': fixture['name']})
        .eq('id', userAKosId)
        .select('id')
        .maybeSingle();

    final deletedRow = await _client
        .from('kos')
        .delete()
        .eq('id', userAKosId)
        .select('id')
        .maybeSingle();

    String? unauthorizedInsertId;
    var insertDenied = false;
    final testSuffix = DateTime.now().microsecondsSinceEpoch;
    try {
      final insertedRow = await _client
          .from('kos')
          .insert({
            'owner_id': userAId,
            'name': '[RLS TEST] unauthorized insert $testSuffix',
            'address': 'RLS test fixture',
            'price': 0,
          })
          .select('id')
          .single();
      final insertedId = insertedRow['id'];
      if (insertedId is! String) {
        throw const FormatException('ID kos hasil tes tidak valid.');
      }
      unauthorizedInsertId = insertedId;
    } on PostgrestException catch (error) {
      if (error.code != '42501') rethrow;
      insertDenied = true;
    }

    return KosSecurityTestResult(
      updateDenied: updatedRow == null,
      deleteDenied: deletedRow == null,
      insertDenied: insertDenied,
      unauthorizedInsertId: unauthorizedInsertId,
    );
  }

  String get _currentUserId {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Login diperlukan untuk mengakses kos.');
    }
    return userId;
  }
}
