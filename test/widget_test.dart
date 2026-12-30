// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kos_finder/auth_service.dart';
import 'package:kos_finder/home_page.dart';
import 'package:kos_finder/login_page.dart';
import 'package:kos_finder/profile_service.dart';
import 'package:kos_finder/register_page.dart';
import 'package:kos_finder/role_guard.dart';

void main() {
  testWidgets('home page keeps the existing KosFinder content', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          authService: _FakeAuthService(),
          profileService: _FakeProfileService(),
          email: 'learner@example.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('KosFinder'), findsOneWidget);
    expect(find.text('Temukan kos yang cocok untukmu'), findsOneWidget);
    expect(find.text('Nama: Nara'), findsOneWidget);
    expect(find.text('Email: learner@example.com'), findsOneWidget);
    expect(find.text('Role: seeker'), findsOneWidget);
  });

  testWidgets('seeker only sees kos browsing and detail menus', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          authService: _FakeAuthService(),
          profileService: _FakeProfileService(
            const Profile(id: 'seeker-id', name: 'Sita', role: 'seeker'),
          ),
          email: 'sita@example.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-action-browse')), findsOneWidget);
    expect(find.byKey(const Key('home-action-viewDetails')), findsOneWidget);
    expect(find.byKey(const Key('home-action-myKos')), findsNothing);
    expect(find.byKey(const Key('home-action-manageData')), findsNothing);
  });

  testWidgets('owner sees kos management menus but not admin menu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          authService: _FakeAuthService(),
          profileService: _FakeProfileService(
            const Profile(id: 'owner-id', name: 'Omar', role: 'owner'),
          ),
          email: 'omar@example.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-action-myKos')), findsOneWidget);
    expect(find.byKey(const Key('home-action-addKos')), findsOneWidget);
    expect(find.byKey(const Key('home-action-editKos')), findsOneWidget);
    expect(find.byKey(const Key('home-action-deleteKos')), findsOneWidget);
    expect(find.byKey(const Key('home-action-manageData')), findsNothing);
  });

  testWidgets('admin sees manage data menu', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          authService: _FakeAuthService(),
          profileService: _FakeProfileService(
            const Profile(id: 'admin-id', name: 'Admin', role: 'admin'),
          ),
          email: 'admin@example.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-action-manageData')), findsOneWidget);
    expect(find.byKey(const Key('home-action-addKos')), findsNothing);
  });

  test(
    'only owners can edit or delete their own kos; admins can manage all',
    () {
      expect(RoleGuard.actionsFor('unknown-role'), isEmpty);
      expect(
        RoleGuard.canEditKos(
          role: 'owner',
          ownerId: 'owner-1',
          userId: 'owner-1',
        ),
        isTrue,
      );
      expect(
        RoleGuard.canDeleteKos(
          role: 'owner',
          ownerId: 'owner-2',
          userId: 'owner-1',
        ),
        isFalse,
      );
      expect(
        RoleGuard.canEditKos(
          role: 'seeker',
          ownerId: 'seeker-1',
          userId: 'seeker-1',
        ),
        isFalse,
      );
      expect(
        RoleGuard.canDeleteKos(
          role: 'admin',
          ownerId: 'owner-2',
          userId: 'admin-1',
        ),
        isTrue,
      );
    },
  );

  testWidgets('logout button signs out', (WidgetTester tester) async {
    final authService = _FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          authService: authService,
          profileService: _FakeProfileService(),
          email: 'learner@example.com',
        ),
      ),
    );

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(authService.signOutCalls, 1);
  });

  testWidgets('login rejects empty email and password', (
    WidgetTester tester,
  ) async {
    final authService = _FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(home: LoginPage(authService: authService)),
    );

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Email wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
    expect(authService.signInCalls, 0);
  });

  testWidgets('register rejects empty fields', (WidgetTester tester) async {
    final authService = _FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(home: RegisterPage(authService: authService)),
    );

    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Email wajib diisi.'), findsOneWidget);
    expect(find.text('Nama wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
    expect(find.text('Konfirmasi password wajib diisi.'), findsOneWidget);
    expect(find.text('Role wajib dipilih.'), findsOneWidget);
    expect(authService.signUpCalls, 0);
  });

  testWidgets('register rejects passwords that do not match', (
    WidgetTester tester,
  ) async {
    final authService = _FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(home: RegisterPage(authService: authService)),
    );

    await tester.enterText(
      find.byKey(const Key('register-email')),
      'learner@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'password123',
    );
    await tester.enterText(
      find.byKey(const Key('register-confirm-password')),
      'different123',
    );
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi password tidak cocok.'), findsOneWidget);
    expect(authService.signUpCalls, 0);
  });

  testWidgets('register sends the chosen name and role', (
    WidgetTester tester,
  ) async {
    final authService = _FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(home: LoginPage(authService: authService)),
    );

    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('register-name')),
      'Nara Putri',
    );
    await tester.enterText(
      find.byKey(const Key('register-email')),
      'nara@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'password123',
    );
    await tester.enterText(
      find.byKey(const Key('register-confirm-password')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('register-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pemilik kos (owner)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pumpAndSettle();

    expect(authService.signUpCalls, 1);
    expect(authService.registeredName, 'Nara Putri');
    expect(authService.registeredRole, 'owner');
  });
}

class _FakeAuthService implements AuthService {
  int signInCalls = 0;
  int signUpCalls = 0;
  int signOutCalls = 0;
  String? registeredName;
  String? registeredRole;

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls++;
  }

  @override
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    signUpCalls++;
    registeredName = name;
    registeredRole = role;
    return true;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakeProfileService implements ProfileService {
  _FakeProfileService([
    this.profile = const Profile(id: 'user-id', name: 'Nara', role: 'seeker'),
  ]);

  final Profile profile;

  @override
  Future<Profile> getCurrentProfile() async => profile;
}
