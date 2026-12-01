import '../network/api_client.dart';

/// Registro del dispositivo autenticado. El FID se obtiene del cliente
/// Firebase; las credenciales de Firebase Admin nunca se usan en el móvil.
class PushRegistrationRepository {
  PushRegistrationRepository(this._api);
  final ApiClient _api;

  Future<void> register(String accessToken, String installationId) async {
    if (accessToken.isEmpty || installationId.trim().isEmpty) {
      throw const ApiFailure('Falta el token de acceso o del dispositivo.');
    }
    await _api.put('mobile/push-token', {
      'token': installationId.trim(),
    }, bearerToken: accessToken);
  }

  Future<void> remove(String accessToken) async {
    if (accessToken.isEmpty) return;
    await _api.delete('mobile/push-token', bearerToken: accessToken);
  }
}
