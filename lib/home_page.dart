import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'profile_service.dart';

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
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Temukan kos yang cocok untukmu'),
                const SizedBox(height: 16),
                Text('Nama: ${profile.name}'),
                Text('Email: ${widget.email ?? '-'}'),
                Text('Role: ${profile.role}'),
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
}
