import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'profile_service.dart';
import 'role_guard.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.authService,
    required this.profileService,
    required this.email,
    super.key,
  });

  final AuthService authService;
  final ProfileService profileService;
  final String? email;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _errorMessage;
  late final Future<Profile> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = widget.profileService.getCurrentProfile();
  }

  Future<void> _signOut() async {
    setState(() => _errorMessage = null);
    try {
      await widget.authService.signOut();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Tidak dapat keluar: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KosFinder'),
        actions: [
          TextButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
        ],
      ),
      body: Center(
        child: FutureBuilder<Profile>(
          future: _profileFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Gagal memuat profil: ${snapshot.error}',
                textAlign: TextAlign.center,
              );
            }
            if (!snapshot.hasData) {
              return const CircularProgressIndicator();
            }

            final profile = snapshot.data!;
            final actions = RoleGuard.actionsFor(profile.role);
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Temukan kos yang cocok untukmu',
                  style: TextStyle(fontSize: 20),
                ),
                const SizedBox(height: 16),
                Text('Nama: ${profile.name}'),
                Text('Email: ${widget.email ?? '-'}'),
                Text('Role: ${profile.role}'),
                const SizedBox(height: 24),
                if (actions.isEmpty)
                  const Text('Role tidak dikenali. Menu dibatasi.')
                else ...[
                  for (final action in actions)
                    Card(
                      child: ListTile(
                        key: Key('home-action-${action.name}'),
                        leading: Icon(_iconFor(action)),
                        title: Text(_labelFor(action)),
                        onTap: () => _showNotImplementedMessage(action),
                      ),
                    ),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  String _labelFor(KosAction action) {
    return switch (action) {
      KosAction.browse => 'Daftar Kos',
      KosAction.viewDetails => 'Detail Kos',
      KosAction.myKos => 'My Kos',
      KosAction.addKos => 'Tambah Kos',
      KosAction.editKos => 'Edit Kos Milik Saya',
      KosAction.deleteKos => 'Hapus Kos Milik Saya',
      KosAction.manageData => 'Kelola Data',
    };
  }

  IconData _iconFor(KosAction action) {
    return switch (action) {
      KosAction.browse => Icons.search,
      KosAction.viewDetails => Icons.info_outline,
      KosAction.myKos => Icons.home_work_outlined,
      KosAction.addKos => Icons.add_home_work_outlined,
      KosAction.editKos => Icons.edit_outlined,
      KosAction.deleteKos => Icons.delete_outline,
      KosAction.manageData => Icons.admin_panel_settings_outlined,
    };
  }

  void _showNotImplementedMessage(KosAction action) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${_labelFor(action)} belum terhubung ke fitur data kos.',
        ),
      ),
    );
  }
}
