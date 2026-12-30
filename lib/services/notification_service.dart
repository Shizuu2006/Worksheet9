import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_keys.dart';

class NotificationService {
  NotificationService(this._client, {FirebaseMessaging? messaging})
    : _messagingOverride = messaging;

  final SupabaseClient _client;
  final FirebaseMessaging? _messagingOverride;

  FirebaseMessaging get _messaging =>
      _messagingOverride ?? FirebaseMessaging.instance;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  Future<void>? _initialization;
  Future<void> _pendingWrite = Future<void>.value();
  String? _lastKnownToken;
  String? _lastSavedToken;
  bool _notificationsAllowed = false;
  bool _loggingOut = false;

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    if (!_isSupportedPlatform) return;

    await requestPermission();

    final token = await _fetchFcmToken();
    if (kDebugMode && token != null) {
      debugPrint('FCM token (debug only): $token');
    }
    _lastKnownToken = token;
    final userId = _client.auth.currentUser?.id;
    if (userId != null && token != null) {
      if (_notificationsAllowed) {
        await _saveToken(token, userId);
      } else {
        await _deleteTokenRow(token, userId);
      }
    }

    _authSubscription = _client.auth.onAuthStateChange.listen((authState) {
      final signedInUserId = authState.session?.user.id;
      if (signedInUserId == null) {
        _loggingOut = true;
        _lastSavedToken = null;
        return;
      }

      _loggingOut = false;
      if (_notificationsAllowed) _scheduleCurrentTokenSave(signedInUserId);
    }, onError: _reportBackgroundError);

    _tokenSubscription = _fcmTokenRefresh.listen((token) {
      _lastKnownToken = token;
      final userId = _client.auth.currentUser?.id;
      if (userId == null || !_notificationsAllowed || _loggingOut) return;
      _scheduleTokenSave(token, userId);
    }, onError: _reportBackgroundError);

    _foregroundSubscription = FirebaseMessaging.onMessage.listen(
      _showForegroundMessage,
      onError: _reportBackgroundError,
    );
  }

  Future<AuthorizationStatus> requestPermission() async {
    if (!_isSupportedPlatform) {
      throw UnsupportedError('FCM permission is only configured for Android.');
    }

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final status = settings.authorizationStatus;
    _notificationsAllowed =
        status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
    debugPrint('FCM permission status: ${_permissionStatusName(status)}');
    return status;
  }

  Future<String?> getToken() async {
    if (!_isSupportedPlatform) return null;

    final token = await _fetchFcmToken();
    _lastKnownToken = token;
    final userId = _client.auth.currentUser?.id;
    if (token != null && userId != null && _notificationsAllowed) {
      await _saveToken(token, userId);
    }
    return token;
  }

  Future<void> unregisterCurrentToken() async {
    if (!_isSupportedPlatform) return;

    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    _loggingOut = true;
    var removed = false;
    try {
      final currentToken = _lastKnownToken ?? await _fetchFcmToken();
      if (currentToken != null) {
        await _queueWrite(() => _deleteTokenRow(currentToken, userId));
      }
      final previousToken = _lastSavedToken;
      if (previousToken != null && previousToken != currentToken) {
        await _queueWrite(() => _deleteTokenRow(previousToken, userId));
      }
      _lastSavedToken = null;
      removed = true;
    } finally {
      if (!removed) _loggingOut = false;
    }
  }

  void resumeAfterFailedLogout() {
    if (!_isSupportedPlatform) return;

    _loggingOut = false;
    final userId = _client.auth.currentUser?.id;
    if (userId == null || !_notificationsAllowed) return;

    _scheduleCurrentTokenSave(userId);
  }

  Future<void> _registerCurrentToken(String userId) async {
    if (!_notificationsAllowed || _loggingOut) return;
    final token = await _fetchFcmToken();
    if (token == null) return;
    _lastKnownToken = token;
    await _saveToken(token, userId);
  }

  Future<void> _saveToken(String token, String userId) {
    return _queueWrite(() async {
      if (!_notificationsAllowed ||
          _loggingOut ||
          _client.auth.currentUser?.id != userId) {
        return;
      }

      final previousToken = _lastSavedToken;
      if (previousToken != null && previousToken != token) {
        await _deleteTokenRow(previousToken, userId);
      }
      if (_loggingOut || _client.auth.currentUser?.id != userId) return;

      await _client.from('device_tokens').upsert({
        'token': token,
        'user_id': userId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'token');
      _lastSavedToken = token;
    });
  }

  Future<void> _deleteTokenRow(String token, String userId) async {
    await _client
        .from('device_tokens')
        .delete()
        .eq('token', token)
        .eq('user_id', userId);
  }

  Future<void> _queueWrite(Future<void> Function() write) {
    final nextWrite = _pendingWrite.then((_) => write());
    // Keep the queue usable; callers still receive errors from nextWrite.
    _pendingWrite = nextWrite.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return nextWrite;
  }

  String _permissionStatusName(AuthorizationStatus status) {
    return switch (status) {
      AuthorizationStatus.authorized => 'authorized',
      AuthorizationStatus.denied ||
      AuthorizationStatus.deniedPermanently => 'denied',
      AuthorizationStatus.notDetermined => 'notDetermined',
      AuthorizationStatus.provisional => 'provisional',
    };
  }

  Future<String?> _fetchFcmToken() {
    // FID registration changes the backend identifier; this table stores FCM tokens.
    // ignore: deprecated_member_use
    return _messaging.getToken();
  }

  Stream<String> get _fcmTokenRefresh {
    // Keep this paired with getToken so refreshes update the same token table.
    // ignore: deprecated_member_use
    return _messaging.onTokenRefresh;
  }

  void _scheduleCurrentTokenSave(String userId) {
    unawaited(
      _registerCurrentToken(userId)
          .then<void>((_) {}, onError: _reportBackgroundError),
    );
  }

  void _scheduleTokenSave(String token, String userId) {
    unawaited(
      _saveToken(
        token,
        userId,
      ).then<void>((_) {}, onError: _reportBackgroundError),
    );
  }

  bool get _isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _reportBackgroundError(Object error, StackTrace stackTrace) {
    debugPrint('Notification token operation failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  void _showForegroundMessage(RemoteMessage message) {
    final title = message.notification?.title;
    final body = message.notification?.body;
    final text = [
      title,
      body,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join('\n');
    final messenger = messengerKey.currentState;
    if (messenger == null) {
      debugPrint('Foreground FCM arrived before ScaffoldMessenger mounted.');
      return;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text(text.isEmpty ? 'Notifikasi baru dari KosFinder.' : text),
      ),
    );
  }

  Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
  }
}
