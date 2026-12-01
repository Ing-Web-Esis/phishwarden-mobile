/// Datos enviados en el campo `data` de una alerta de simulación FCM.
class SimulationAlert {
  const SimulationAlert({
    required this.type,
    required this.campaignId,
    this.lessonId,
  });
  final String type;
  final String campaignId;
  final int? lessonId;

  static SimulationAlert? parse(Map<String, dynamic> data) {
    final type = data['tipoAlerta'];
    if (type != 'SIMULATION_CLICK' && type != 'SIMULATION_SUBMIT') return null;
    final campaignId = data['campanaId'];
    if (campaignId is! String || campaignId.trim().isEmpty) return null;
    final lessonId = int.tryParse('${data['microleccionId'] ?? ''}');
    return SimulationAlert(
      type: type as String,
      campaignId: campaignId,
      lessonId: lessonId != null && lessonId > 0 ? lessonId : null,
    );
  }
}
