import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models/link_models.dart';

abstract interface class SessionStore {
  Future<LinkResult?> read();
  Future<void> write(LinkResult result);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'employee_session';
  final FlutterSecureStorage _storage;

  @override
  Future<LinkResult?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return null;
      final token = data['accessToken'];
      final email = data['email'];
      if (token is! String ||
          token.isEmpty ||
          email is! String ||
          email.isEmpty) {
        return null;
      }
      return LinkResult(
        companyCode: '',
        email: email,
        isDemo: false,
        userId: data['userId'] as String?,
        companyName: data['companyName'] as String?,
        accessToken: token,
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(LinkResult result) async {
    if (result.isDemo || result.accessToken == null) return;
    await _storage.write(
      key: _key,
      value: jsonEncode({
        'email': result.email,
        'userId': result.userId,
        'companyName': result.companyName,
        'accessToken': result.accessToken,
      }),
    );
  }

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
