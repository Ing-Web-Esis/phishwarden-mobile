import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phishwarden_movil/core/network/api_client.dart';
import 'package:phishwarden_movil/core/notifications/push_registration_repository.dart';
import 'package:phishwarden_movil/core/notifications/simulation_alert.dart';

void main() {
  test('Registra y desvincula el token FCM del empleado autenticado', () async {
    final requests = <http.Request>[];
    final api = ApiClient(
      baseUrl: 'http://localhost:3000',
      client: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({'pushHabilitado': request.method == 'PUT'}),
          200,
        );
      }),
    );
    addTearDown(api.close);

    final registration = PushRegistrationRepository(api);
    await registration.register('employee-jwt', '  fcm-token  ');
    await registration.remove('employee-jwt');

    expect(requests.map((request) => request.method), ['PUT', 'DELETE']);
    expect(requests.map((request) => request.url.path), [
      '/mobile/push-token',
      '/mobile/push-token',
    ]);
    expect(requests.map((request) => request.headers['authorization']), [
      'Bearer employee-jwt',
      'Bearer employee-jwt',
    ]);
    expect(jsonDecode(requests.first.body), {'token': 'fcm-token'});
  });

  test('Identifica una alerta de simulacion y su microleccion', () {
    final alert = SimulationAlert.parse({
      'tipoAlerta': 'SIMULATION_SUBMIT',
      'campanaId': 'a2cf1f32-b607-40a0-976c-f55f3983e322',
      'microleccionId': '8',
    });
    expect(alert?.type, 'SIMULATION_SUBMIT');
    expect(alert?.campaignId, 'a2cf1f32-b607-40a0-976c-f55f3983e322');
    expect(alert?.lessonId, 8);
    expect(
      SimulationAlert.parse({'tipoAlerta': 'OTHER', 'campanaId': '15'}),
      isNull,
    );
  });
}
