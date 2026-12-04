import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/navigation/main_tabs.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/mock_auth_repository.dart';
import '../features/auth/data/api_auth_repository.dart';
import '../features/auth/data/models/link_models.dart';
import '../features/auth/data/session_store.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/data/report_repository.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/ranking/data/ranking_repository.dart';
import '../features/ranking/presentation/ranking_screen.dart';
import '../core/network/api_client.dart';
import '../core/network/api_config.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../core/notifications/notification_service.dart';
import '../core/notifications/firebase_push_service.dart';
import '../core/notifications/push_registration_repository.dart';
import '../core/notifications/simulation_alert.dart';
import '../features/training/data/lesson_repository.dart';
import '../features/training/presentation/lesson_screen.dart';
import '../features/training/presentation/notification_practice_screen.dart';
import '../features/training/data/training_repository.dart';
import '../features/training/presentation/training_screen.dart';
import '../features/training/presentation/training_lesson_screen.dart';

class PhishWardenApp extends StatefulWidget {
  const PhishWardenApp({
    super.key,
    this.repository,
    this.apiClient,
    this.notifications,
    this.lessons,
    this.sessionStore,
    this.enablePush = false,
  });
  final AuthRepository? repository;
  final ApiClient? apiClient;
  final NotificationService? notifications;
  final LessonRepository? lessons;
  final SessionStore? sessionStore;
  final bool enablePush;

  @override
  State<PhishWardenApp> createState() => _PhishWardenAppState();
}

class _PhishWardenAppState extends State<PhishWardenApp>
    with WidgetsBindingObserver {
  late final AuthRepository _repository;
  late final ApiClient _api;
  late final NotificationService _notifications;
  FirebasePushService? _push;
  SessionStore? _sessionStore;
  Future<void> _sessionWrite = Future<void>.value();
  late final LessonRepository _lessons;
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _themeMode = ValueNotifier(ThemeMode.system);
  final _trainingRefresh = ValueNotifier(0);
  final _profileRequest = ValueNotifier(0);
  TrainingRepository? _training;
  int? _pendingTrainingId;
  bool _pendingAlertProfile = false;

  @override
  void initState() {
    super.initState();
    // La ejecución normal usa NestJS. Los tests pueden inyectar un mock.
    _api = widget.apiClient ?? ApiClient(baseUrl: ApiConfig.baseUrl);
    _repository = widget.repository ?? ApiAuthRepository(_api);
    _notifications = widget.notifications ?? NotificationService();
    _sessionStore = widget.sessionStore;
    if (widget.enablePush) {
      _push = FirebasePushService(
        PushRegistrationRepository(_api),
        _notifications,
        onReceived: () {
          _trainingRefresh.value++;
        },
        onOpened: _openSimulationAlert,
      );
    }
    _lessons = widget.lessons ?? LocalLessonRepository();
    _notifications.pendingLesson.addListener(_openPendingLesson);
    _notifications.pendingAlertProfile.addListener(_openPendingAlertProfile);
    WidgetsBinding.instance.addObserver(this);
    _openPendingLesson();
    if (_notifications.pendingAlertProfile.value > 0) {
      _openPendingAlertProfile();
    }
    if (_sessionStore != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_restoreSession());
      });
    }
  }

  Future<void> _restoreSession() async {
    final store = _sessionStore;
    if (store == null) return;
    LinkResult? saved;
    try {
      saved = await store.read();
      final token = saved?.accessToken;
      if (token == null) return;
      await _api.get('mobile/perfil', bearerToken: token);
    } on ApiFailure catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) &&
          _training == null) {
        await store.clear();
        return;
      }
      if (saved == null) return;
    } catch (error) {
      debugPrint('No se pudo restaurar la sesión: $error');
      return;
    }
    if (mounted && _training == null && saved != null) {
      _openAccess(saved, saveSession: false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _training != null) {
      _trainingRefresh.value++;
    }
  }

  void _openSimulationAlert(SimulationAlert alert) {
    _trainingRefresh.value++;
    if (alert.lessonId != null) {
      _notifications.pendingLesson.value = alert.lessonId.toString();
    } else {
      _notifications.pendingAlertProfile.value++;
    }
  }

  void _openPendingAlertProfile() {
    _pendingAlertProfile = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _training == null || !_pendingAlertProfile) return;
      _pendingAlertProfile = false;
      _trainingRefresh.value++;
      _profileRequest.value++;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _openPendingLesson() {
    final id = _notifications.pendingLesson.value;
    if (id == null || id.isEmpty) return;
    _notifications.pendingLesson.value = null;
    final trainingId = int.tryParse(id);
    if (trainingId != null && trainingId > 0) {
      _pendingTrainingId = trainingId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _training != null) {
          _pendingTrainingId = null;
          _openTrainingLesson(trainingId);
        }
      });
      WidgetsBinding.instance.ensureVisualUpdate();
      return;
    }
    // MaterialApp debe haber construido su Navigator antes de abrir la ruta.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openLesson(id);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _openLesson(String id) => _navigatorKey.currentState?.push(
    MaterialPageRoute<void>(
      settings: RouteSettings(name: '/lesson/$id'),
      builder: (_) => LessonScreen(lessonId: id, repository: _lessons),
    ),
  );

  void _openAccess(LinkResult result, {bool saveSession = true}) {
    final navigator = _navigatorKey.currentState!;
    if (result.isDemo) {
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => NotificationPracticeScreen(
            service: _notifications,
            onProfile: () => navigator.maybePop(),
          ),
        ),
      );
      return;
    }
    final training = HttpTrainingRepository(_api, result);
    _training = training;
    if (saveSession && _sessionStore != null) {
      _sessionWrite = _sessionStore!.write(result).catchError((Object error) {
        debugPrint('No se pudo guardar la sesión: $error');
      });
    }
    final accessToken = result.accessToken;
    if (accessToken != null && _push != null) {
      unawaited(
        _push!.start(accessToken).catchError((Object error) {
          debugPrint('No se pudo iniciar Firebase Messaging: $error');
        }),
      );
    }
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => MainTabs(
          profileRequest: _profileRequest,
          profile: ProfileScreen(
            repository: HttpProfileRepository(_api, result),
            reportRepository: result.accessToken == null
                ? null
                : HttpReportRepository(_api, result.accessToken!),
            onReportCreated: () => _trainingRefresh.value++,
            themeMode: _themeMode,
            onThemeChanged: (value) => _themeMode.value = value,
            onLesson: () => _openLesson(LocalLessonRepository.practiceLessonId),
            onTrainingLesson: _openTrainingLesson,
            refresh: _trainingRefresh,
            onLogout: _logout,
          ),
          training: TrainingScreen(
            repository: training,
            onLesson: _openTrainingLesson,
            refresh: _trainingRefresh,
          ),
          ranking: RankingScreen(
            repository: HttpRankingRepository(_api, result),
            refresh: _trainingRefresh,
          ),
        ),
      ),
      (_) => false,
    );
    if (_pendingAlertProfile) _openPendingAlertProfile();
    final pending = _pendingTrainingId;
    _pendingTrainingId = null;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _training != null) _openTrainingLesson(pending);
      });
    }
  }

  void _openTrainingLesson(int id) {
    final repository = _training;
    if (repository == null) return;
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: '/training/$id'),
        builder: (_) => TrainingLessonScreen(
          id: id,
          repository: repository,
          onEvaluated: () => _trainingRefresh.value++,
          onProfile: () {
            _profileRequest.value++;
            _navigatorKey.currentState?.popUntil((route) => route.isFirst);
          },
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final stopPush = _push?.stop();
    await _sessionWrite;
    try {
      await _sessionStore?.clear();
    } catch (error) {
      debugPrint('No se pudo borrar la sesión guardada: $error');
    }
    if (stopPush != null) await stopPush;
    _training = null;
    _pendingTrainingId = null;
    _pendingAlertProfile = false;
    _notifications.pendingLesson.value = null;
    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => _welcome()),
      (_) => false,
    );
  }

  WelcomeScreen _welcome() => WelcomeScreen(
    repository: _repository,
    themeMode: _themeMode.value,
    onThemeChanged: (value) => _themeMode.value = value,
    onLinked: _openAccess,
    isDemo: _repository is MockAuthRepository,
  );

  @override
  void dispose() {
    _notifications.pendingLesson.removeListener(_openPendingLesson);
    _notifications.pendingAlertProfile.removeListener(_openPendingAlertProfile);
    WidgetsBinding.instance.removeObserver(this);
    _push?.dispose();
    _api.close();
    _themeMode.dispose();
    _trainingRefresh.dispose();
    _profileRequest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: _themeMode,
    builder: (context, mode, _) => MaterialApp(
      title: 'PhishWarden MJ',
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: _welcome(),
    ),
  );
}
