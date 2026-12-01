import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phishwarden_movil/app/app.dart';
import 'package:phishwarden_movil/core/network/api_client.dart';
import 'package:phishwarden_movil/core/notifications/notification_service.dart';
import 'package:phishwarden_movil/features/auth/data/models/link_models.dart';
import 'package:phishwarden_movil/features/auth/data/session_store.dart';
import 'package:phishwarden_movil/features/training/presentation/training_lesson_screen.dart';

import 'training_test.dart' show lessonJson;

class MemorySessionStore implements SessionStore {
  MemorySessionStore(this.value);
  LinkResult? value;

  @override
  Future<LinkResult?> read() async => value;

  @override
  Future<void> write(LinkResult result) async {
    value = result;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

const savedSession = LinkResult(
  companyCode: '',
  email: 'test@example.com',
  isDemo: false,
  userId: 'user-1',
  companyName: 'Empresa prueba',
  accessToken: 'saved-jwt',
);

void main() {
  testWidgets(
    'Al abrir una alerta con la app cerrada restaura la sesión y la lección',
    (tester) async {
      final store = MemorySessionStore(savedSession);
      final notifications = NotificationService();
      addTearDown(notifications.pendingLesson.dispose);
      addTearDown(notifications.pendingAlertProfile.dispose);
      notifications.pendingLesson.value = '17';
      var detailLoads = 0;
      final api = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer saved-jwt');
          if (req.url.path == '/mobile/lecciones/17') detailLoads++;
          final Object data = switch (req.url.path) {
            '/mobile/perfil' => {
              'nombre': 'Colaborador',
              'scoreRiesgo': 38,
              'puntosTotales': 40,
              'rachaDiasSeguros': 2,
            },
            '/mobile/lecciones/17' => lessonJson,
            '/mobile/lecciones' => {
              'asignadasPendientes': [lessonJson],
              'catalogoDisponible': <Object>[],
              'completadas': <Object>[],
            },
            '/mobile/medallas' => {'puntosTotales': 40, 'medallas': <Object>[]},
            '/mobile/ranking' => {'miPosicion': 0, 'ranking': <Object>[]},
            _ => throw StateError('Unexpected ${req.url.path}'),
          };
          return http.Response(jsonEncode(data), 200);
        }),
      );

      await tester.pumpWidget(
        PhishWardenApp(
          apiClient: api,
          notifications: notifications,
          sessionStore: store,
        ),
      );
      await tester.pumpAndSettle();

      expect(detailLoads, 1);
    expect(find.byType(TrainingLessonScreen), findsOneWidget);
      expect(store.value?.accessToken, 'saved-jwt');
    Navigator.of(tester.element(find.byType(TrainingLessonScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(store.value, isNull);
    expect(find.byKey(const Key('linkButton')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Un JWT vencido se borra y vuelve a vinculación', (tester) async {
    final store = MemorySessionStore(savedSession);
    final api = ApiClient(
      baseUrl: 'http://localhost:3000',
      client: MockClient((req) async {
        expect(req.url.path, '/mobile/perfil');
        return http.Response(jsonEncode({'message': 'Unauthorized'}), 401);
      }),
    );

    await tester.pumpWidget(
      PhishWardenApp(apiClient: api, sessionStore: store),
    );
    await tester.pumpAndSettle();

    expect(store.value, isNull);
    expect(find.byKey(const Key('linkButton')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
