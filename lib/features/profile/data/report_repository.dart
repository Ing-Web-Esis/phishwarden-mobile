import '../../../core/network/api_client.dart';

class SuspiciousLinkReport {
  const SuspiciousLinkReport({
    required this.channel,
    required this.sender,
    required this.url,
    this.description,
  });

  final String channel;
  final String sender;
  final String url;
  final String? description;
}

class ReportReceipt {
  const ReportReceipt({required this.riskScore, required this.safeDays});

  final int riskScore;
  final int safeDays;
}

abstract interface class ReportRepository {
  Future<ReportReceipt> submit(SuspiciousLinkReport report);
}

class HttpReportRepository implements ReportRepository {
  HttpReportRepository(this._api, this._accessToken);

  final ApiClient _api;
  final String _accessToken;

  @override
  Future<ReportReceipt> submit(SuspiciousLinkReport report) async {
    final data = await _api.post('mobile/reportes', {
      'canal': report.channel,
      'remitente': report.sender.trim(),
      'urlSospechosa': report.url.trim(),
      if (report.description?.trim().isNotEmpty == true)
        'descripcion': report.description!.trim(),
    }, bearerToken: _accessToken);
    final risk = data['scoreRiesgo'];
    final streak = data['rachaDiasSeguros'];
    if (risk is! int || streak is! int) {
      throw const ApiFailure(
        'El servidor no devolvió el resultado del reporte.',
      );
    }
    return ReportReceipt(riskScore: risk, safeDays: streak);
  }
}
