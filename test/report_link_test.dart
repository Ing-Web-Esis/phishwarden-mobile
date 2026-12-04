import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phishwarden_movil/core/network/api_client.dart';
import 'package:phishwarden_movil/core/theme/app_theme.dart';
import 'package:phishwarden_movil/features/profile/data/report_repository.dart';
import 'package:phishwarden_movil/features/profile/data/profile_repository.dart';
import 'package:phishwarden_movil/features/profile/presentation/profile_screen.dart';
import 'package:phishwarden_movil/features/profile/presentation/report_link_screen.dart';

class _FakeReportRepository implements ReportRepository {
  _FakeReportRepository({this.onSubmit});

  final VoidCallback? onSubmit;
  int calls = 0;
  SuspiciousLinkReport? lastReport;

  @override
  Future<ReportReceipt> submit(SuspiciousLinkReport report) async {
    calls++;
    lastReport = report;
    onSubmit?.call();
    return const ReportReceipt(riskScore: 35, safeDays: 5);
  }
}

class _FakeProfileRepository implements ProfileRepository {
  int safeDays = 4;

  @override
  Future<EmployeeProfile> load() async => EmployeeProfile(
    email: 'alumna@empresa.example',
    companyName: 'Empresa prueba',
    riskScore: safeDays == 4 ? 40 : 35,
    safeDays: safeDays,
  );
}

void main() {
  test('Envía el reporte autenticado con los campos del backend', () async {
    final api = ApiClient(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/mobile/reportes');
        expect(request.headers['Authorization'], 'Bearer employee-jwt');
        expect(jsonDecode(request.body), {
          'canal': 'sms',
          'remitente': '999 123 456',
          'urlSospechosa': 'https://enlace.example/aviso',
          'descripcion': 'Pide datos personales',
        });
        return http.Response(
          jsonEncode({'scoreRiesgo': 35, 'rachaDiasSeguros': 5}),
          201,
        );
      }),
    );
    addTearDown(api.close);

    final receipt = await HttpReportRepository(api, 'employee-jwt').submit(
      const SuspiciousLinkReport(
        channel: 'sms',
        sender: ' 999 123 456 ',
        url: ' https://enlace.example/aviso ',
        description: ' Pide datos personales ',
      ),
    );
    expect(receipt.riskScore, 35);
    expect(receipt.safeDays, 5);
  });

  testWidgets('Valida el formulario y muestra la racha confirmada', (
    tester,
  ) async {
    final repository = _FakeReportRepository();
    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ReportLinkScreen(
          repository: repository,
          onReported: () => refreshed++,
        ),
      ),
    );
    await tester.ensureVisible(find.text('Enviar reporte'));
    await tester.tap(find.text('Enviar reporte'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe el remitente.'), findsOneWidget);
    expect(find.text('Pega el enlace que quieres reportar.'), findsOneWidget);
    expect(repository.calls, 0);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'SMS'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'SMS'));
    await tester.ensureVisible(find.byType(TextFormField).at(0));
    await tester.enterText(find.byType(TextFormField).at(0), '999 123 456');
    await tester.ensureVisible(find.byType(TextFormField).at(1));
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'https://enlace.example/aviso',
    );
    await tester.ensureVisible(find.text('Enviar reporte'));
    await tester.tap(find.text('Enviar reporte'));
    await tester.pumpAndSettle();

    expect(repository.calls, 1);
    expect(repository.lastReport?.channel, 'sms');
    expect(refreshed, 1);
    expect(find.text('Reporte enviado'), findsOneWidget);
    expect(find.text('5 días'), findsOneWidget);
    expect(find.text('Riesgo actual: 35/100'), findsOneWidget);
  });

  testWidgets('El perfil abre el reporte y refresca la racha al regresar', (
    tester,
  ) async {
    final profile = _FakeProfileRepository();
    final reports = _FakeReportRepository(onSubmit: () => profile.safeDays = 5);
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProfileScreen(
          repository: profile,
          reportRepository: reports,
          themeMode: mode,
          onThemeChanged: (_) {},
          onLesson: () {},
          onLogout: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('4 días'), findsOneWidget);
    await tester.ensureVisible(find.text('Reportar enlace'));
    await tester.tap(find.text('Reportar enlace'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'remitente@example.test',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'https://enlace.example/aviso',
    );
    await tester.ensureVisible(find.text('Enviar reporte'));
    await tester.tap(find.text('Enviar reporte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver a mi perfil'));
    await tester.pumpAndSettle();

    expect(reports.calls, 1);
    expect(find.text('5 días'), findsOneWidget);
    expect(find.text('Tus simulaciones'), findsNothing);
  });
}
