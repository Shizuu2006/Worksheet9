import 'package:flutter/material.dart';

import 'auth_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({required this.authService, super.key});

  final AuthService authService;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _errorMessage;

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Temukan kos yang cocok untukmu'),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
