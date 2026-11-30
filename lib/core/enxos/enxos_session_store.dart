import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EnxosLocalSession {
  const EnxosLocalSession({
    required this.publicId,
    required this.tokenPortao,
    required this.modules,
  });

  final String publicId;
  final String tokenPortao;
  final Map<String, dynamic>? modules;

  bool get isValid => publicId.trim().isNotEmpty && tokenPortao.trim().isNotEmpty;
}

class EnxosSessionStore {
  EnxosSessionStore({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _sessionKey = 'enxos.global.session.v1';
  static const _biometricsPreference = 'biometrics_enabled';

  final FlutterSecureStorage _secureStorage;

  Future<void> saveSession(EnxosLocalSession session) async {
    if (!session.isValid) {
      await clearSession();
      return;
    }

    await _secureStorage.write(
      key: _sessionKey,
      value: jsonEncode({
        'public_id': session.publicId,
        'token_portao': session.tokenPortao,
        'modules': session.modules,
      }),
    );
  }

  Future<EnxosLocalSession?> readSession() async {
    final encoded = await _secureStorage.read(key: _sessionKey);
    if (encoded == null || encoded.isEmpty) return null;

    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) {
        await clearSession();
        return null;
      }

      final publicId = decoded['public_id'];
      final tokenPortao = decoded['token_portao'];
      final rawModules = decoded['modules'];
      final modules = rawModules is Map
          ? Map<String, dynamic>.from(rawModules)
          : null;
      final session = EnxosLocalSession(
        publicId: publicId is String ? publicId : '',
        tokenPortao: tokenPortao is String ? tokenPortao : '',
        modules: modules,
      );
      if (!session.isValid) {
        await clearSession();
        return null;
      }
      return session;
    } on FormatException {
      await clearSession();
      return null;
    } on TypeError {
      await clearSession();
      return null;
    }
  }

  Future<void> clearSession() => _secureStorage.delete(key: _sessionKey);

  Future<bool> readBiometricsEnabled() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_biometricsPreference) ?? false;
  }

  Future<void> writeBiometricsEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(_biometricsPreference, enabled);
    if (!saved) {
      throw StateError('Não foi possível salvar a preferência biométrica.');
    }
  }
}
