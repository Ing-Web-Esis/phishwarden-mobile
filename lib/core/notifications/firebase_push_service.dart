import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'notification_service.dart';
import 'push_registration_repository.dart';
import 'simulation_alert.dart';

/// Conecta FCM con la sesión del colaborador y el backend.
class FirebasePushService {
  FirebasePushService(
    this._registration,
    this._notifications, {
    required this.onReceived,
    required this.onOpened,
  });

  final PushRegistrationRepository _registration;
  final NotificationService _notifications;
  final VoidCallback onReceived;
  final ValueChanged<SimulationAlert> onOpened;
  StreamSubscription<String>? _tokenChanges;
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _opened;
  String? _accessToken;
  Future<void> _registrationQueue = Future<void>.value();
  bool _handledInitialMessage = false;

  bool get _available =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      Firebase.apps.isNotEmpty;

  Future<void> start(String accessToken) async {
    _accessToken = accessToken;
    if (!_available) return;

    final messaging = FirebaseMessaging.instance;
    _foreground ??= FirebaseMessaging.onMessage.listen((message) {
      final alert = SimulationAlert.parse(message.data);
      if (alert == null || _accessToken == null) return;
      onReceived();
      unawaited(
        _notifications
            .showSimulationAlert(
              campaignId: alert.campaignId,
              submitted: alert.type == 'SIMULATION_SUBMIT',
              title: message.notification?.title ?? 'Alerta de simulación',
              body:
                  message.notification?.body ??
                  'Revisa tu resultado en PhishWarden.',
              lessonId: alert.lessonId,
            )
            .catchError((Object error) {
              debugPrint('No se pudo mostrar la alerta: $error');
            }),
      );
    });
    _opened ??= FirebaseMessaging.onMessageOpenedApp.listen(_openMessage);
    _tokenChanges ??= messaging.onRegistered.listen((fid) {
      final session = _accessToken;
      if (session != null) {
        _registrationQueue = _registrationQueue.then(
          (_) => _register(session, fid),
        );
        unawaited(_registrationQueue);
      }
    });

    if (!_handledInitialMessage) {
      _handledInitialMessage = true;
      final initial = await messaging.getInitialMessage();
      if (initial != null) _openMessage(initial);
    }

    await messaging.requestPermission();
    await messaging.register();
  }

  void _openMessage(RemoteMessage message) {
    final alert = SimulationAlert.parse(message.data);
    if (alert != null && _accessToken != null) onOpened(alert);
  }

  Future<void> _register(String session, String token) async {
    if (_accessToken != session) return;
    try {
      await _registration.register(session, token);
    } catch (error) {
      debugPrint('No se pudo registrar el dispositivo para alertas: $error');
    }
  }

  Future<void> stop() async {
    final session = _accessToken;
    _accessToken = null;
    if (session == null) return;
    await _registrationQueue;
    try {
      await _registration.remove(session);
    } catch (error) {
      debugPrint('No se pudo desvincular el dispositivo: $error');
    }
    if (_available) {
      try {
        await FirebaseMessaging.instance.unregister();
      } catch (error) {
        debugPrint('No se pudo cancelar el registro de Firebase: $error');
      }
    }
  }

  void dispose() {
    _accessToken = null;
    if (_tokenChanges != null) unawaited(_tokenChanges!.cancel());
    if (_foreground != null) unawaited(_foreground!.cancel());
    if (_opened != null) unawaited(_opened!.cancel());
  }
}
