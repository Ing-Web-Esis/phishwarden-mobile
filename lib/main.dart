import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app/app.dart';
import 'core/notifications/notification_service.dart';
import 'features/auth/data/session_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('No se pudo conectar con Firebase: $error');
  }
  final notifications = NotificationService();
  try {
    await notifications.initialize();
  } catch (error) {
    // Mantiene la bienvenida disponible; el botón permite reintentar.
    debugPrint('No se pudo inicializar notificaciones: $error');
  }
  runApp(
    PhishWardenApp(
      notifications: notifications,
      sessionStore: SecureSessionStore(),
      enablePush: true,
    ),
  );
}
