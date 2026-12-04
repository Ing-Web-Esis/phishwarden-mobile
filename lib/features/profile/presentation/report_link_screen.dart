import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../data/report_repository.dart';

class ReportLinkScreen extends StatefulWidget {
  const ReportLinkScreen({
    super.key,
    required this.repository,
    required this.onReported,
  });

  final ReportRepository repository;
  final VoidCallback onReported;

  @override
  State<ReportLinkScreen> createState() => _ReportLinkScreenState();
}

class _ReportLinkScreenState extends State<ReportLinkScreen> {
  final _formKey = GlobalKey<FormState>();
  final _sender = TextEditingController();
  final _url = TextEditingController();
  final _description = TextEditingController();
  String _channel = 'email';
  bool _submitting = false;
  String? _error;
  ReportReceipt? _receipt;

  @override
  void dispose() {
    _sender.dispose();
    _url.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final receipt = await widget.repository.submit(
        SuspiciousLinkReport(
          channel: _channel,
          sender: _sender.text,
          url: _url.text,
          description: _description.text,
        ),
      );
      if (!mounted) return;
      setState(() => _receipt = receipt);
      widget.onReported();
    } on ApiFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo enviar el reporte. Inténtalo más tarde.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reportar enlace'),
        backgroundColor: colors.surface,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
              child: _receipt == null
                  ? _reportForm(context)
                  : _success(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _reportForm(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'SEGURIDAD PERSONAL',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppTheme.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '¿Recibiste un enlace sospechoso?',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Cuéntanos dónde lo recibiste. No necesitas abrir el enlace para reportarlo.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: AppTheme.gold),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Tu reporte ayuda a mantener una racha segura. Nunca incluyas contraseñas.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('¿Dónde llegó?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final option in [
                ('email', 'Correo'),
                ('sms', 'SMS'),
                ('otro', 'Otro'),
              ])
                ChoiceChip(
                  label: Text(option.$2),
                  selected: _channel == option.$1,
                  onSelected: _submitting
                      ? null
                      : (_) => setState(() => _channel = option.$1),
                ),
            ],
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _sender,
            maxLength: 150,
            enabled: !_submitting,
            decoration: InputDecoration(
              labelText: _channel == 'sms' ? 'Número remitente' : 'Remitente',
              hintText: _channel == 'sms'
                  ? 'Número que envió el SMS'
                  : 'Correo o nombre del remitente',
              prefixIcon: const Icon(Icons.person_outline),
            ),
            validator: (value) =>
                value?.trim().isEmpty == true ? 'Escribe el remitente.' : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _url,
            maxLength: 500,
            enabled: !_submitting,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Enlace sospechoso',
              hintText: 'Pega el enlace sin abrirlo',
              prefixIcon: Icon(Icons.link),
            ),
            validator: (value) => value?.trim().isEmpty == true
                ? 'Pega el enlace que quieres reportar.'
                : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _description,
            maxLength: 1000,
            maxLines: 3,
            enabled: !_submitting,
            decoration: const InputDecoration(
              labelText: '¿Qué te hizo sospechar? (opcional)',
              alignLabelWithHint: true,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: colors.error)),
            const SizedBox(height: 4),
            Text(
              'Si la solicitud tardó, revisa tu perfil antes de volver a enviarla.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Enviar reporte'),
          ),
        ],
      ),
    );
  }

  Widget _success(BuildContext context) {
    final receipt = _receipt!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 32),
        Center(
          child: CircleAvatar(
            radius: 32,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            child: const Icon(Icons.check, size: 32, color: AppTheme.lowRisk),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Reporte enviado',
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Gracias por detenerte y avisar antes de abrir el enlace.',
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Text('RACHA SEGURA', style: theme.textTheme.bodySmall),
              Text(
                '${receipt.safeDays} días',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Riesgo actual: ${receipt.riskScore}/100',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver a mi perfil'),
        ),
      ],
    );
  }
}
