import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';
import 'app_keys.dart';
import 'firebase_options.dart';
import 'home_page.dart';
import 'login_page.dart';
import 'profile_service.dart';
import 'services/notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('FCM background message received: ${message.messageId}');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await initializeFirebaseMessaging();
  } on Exception catch (error) {
    runApp(FirebaseInitializationErrorApp(message: error.toString()));
    return;
  }

  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  final supabaseKey = supabasePublishableKey.isNotEmpty
      ? supabasePublishableKey
      : supabaseAnonKey;
  if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
    runApp(const SupabaseConfigurationRequiredApp());
    return;
  }

  try {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  } on Exception catch (error) {
    runApp(SupabaseInitializationErrorApp(message: error.toString()));
    return;
  }

  final client = Supabase.instance.client;
  final notificationService = NotificationService(client);
  try {
    await notificationService.initialize();
  } on Exception catch (error) {
    runApp(FirebaseInitializationErrorApp(message: error.toString()));
    return;
  }

  runApp(
    KosFinderApp(client: client, notificationService: notificationService),
  );
}

Future<void> initializeFirebaseMessaging() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
}

class KosFinderApp extends StatelessWidget {
  const KosFinderApp({
    required this.client,
    required this.notificationService,
    super.key,
  });

  final SupabaseClient client;
  final NotificationService notificationService;

  @override
  Widget build(BuildContext context) {
    final authService = SupabaseAuthService(client, notificationService);
    final profileService = SupabaseProfileService(client);

    return MaterialApp(
      title: 'KosFinder',
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: StreamBuilder<User?>(
        stream: client.auth.onAuthStateChange.map(
          (authState) => authState.session?.user,
        ),
        initialData: client.auth.currentSession?.user,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Text('Gagal memeriksa sesi: ${snapshot.error}'),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              snapshot.data == null) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          return snapshot.data == null
              ? LoginPage(authService: authService)
              : HomePage(
                  authService: authService,
                  profileService: profileService,
                  email: snapshot.data?.email,
                );
        },
      ),
    );
  }
}

class FirebaseInitializationErrorApp extends StatelessWidget {
  const FirebaseInitializationErrorApp({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Gagal menginisialisasi Firebase:\n$message',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class SupabaseConfigurationRequiredApp extends StatelessWidget {
  const SupabaseConfigurationRequiredApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Konfigurasi Supabase belum tersedia. Jalankan aplikasi '
              'dengan --dart-define=SUPABASE_URL=... dan '
              '--dart-define=SUPABASE_ANON_KEY=...',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class SupabaseInitializationErrorApp extends StatelessWidget {
  const SupabaseInitializationErrorApp({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Gagal menginisialisasi Supabase:\n$message',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
