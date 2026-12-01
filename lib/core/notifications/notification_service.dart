import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Adaptador al sistema operativo. No autentica ni recibe mensajes del servidor.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  final pendingLesson = ValueNotifier<String?>(null);
  final pendingAlertProfile = ValueNotifier<int>(0);
  bool _initialized = false;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize() async {
    if (!isSupported || _initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final id = response.payload;
        _handlePayload(id);
      },
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'simulation_alerts',
        'Alertas de simulación',
        description: 'Avisos sobre los resultados de simulaciones',
        importance: Importance.high,
      ),
    );
    // El callback anterior no cubre un arranque con la app terminada.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _handlePayload(launch?.notificationResponse?.payload);
    }
    _initialized = true;
  }

  void _handlePayload(String? payload) {
    if (payload == 'simulation-alert') {
      pendingAlertProfile.value++;
    } else if (payload != null && payload.isNotEmpty) {
      pendingLesson.value = payload;
    }
  }

  Future<void> showSimulationAlert({
    required String campaignId,
    required bool submitted,
    required String title,
    required String body,
    int? lessonId,
  }) async {
    if (!isSupported) return;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (await android?.areNotificationsEnabled() != true) return;
    await _plugin.show(
      id:
          1000 +
          ((campaignId.hashCode & 0x7fffffff) % 100000) * 2 +
          (submitted ? 1 : 0),
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'simulation_alerts',
          'Alertas de simulación',
          channelDescription: 'Avisos sobre los resultados de simulaciones',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: lessonId?.toString() ?? 'simulation-alert',
    );
  }

  Future<bool> showLessonNotification(String lessonId) async {
    if (!isSupported) throw UnsupportedError('Esta prueba requiere Android.');
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()!;
    final granted = await android.requestNotificationsPermission();
    if (granted == false || await android.areNotificationsEnabled() == false) {
      return false;
    }
    await _plugin.show(
      id: 2,
      title: 'Tu microlección está lista',
      body: 'Reconoce un correo de phishing. Toca para aprender.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'microlearning',
          'Microlecciones',
          channelDescription: 'Avisos para iniciar un entrenamiento breve',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: lessonId,
    );
    return true;
  }
}
