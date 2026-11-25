import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'enx_module.dart';

abstract interface class ModuleAuthRepository {
  Future<ModuleAuthResult> authenticate({
    required EnxModule module,
    required String moduleId,
    required String privateId,
  });
}

class ModuleAuthResult {
  const ModuleAuthResult({required this.authenticated, this.sessionCookie});

  final bool authenticated;
  final String? sessionCookie;
}

class NetworkModuleAuthRepository implements ModuleAuthRepository {
  static const String _pigeonLoginUrl = 'https://tts.enxos.online/f/p1319.php';
  static const String _actionHashLoginUrl = 'https://tts.enxos.online/f/ah1319.php';
  static const String _inasxLoginUrl = 'https://tts.enxos.online/f/i1319.php';
  static const String _freemarketLoginUrl = 'https://tts.enxos.online/f/f1319.php';

  @override
  Future<ModuleAuthResult> authenticate({
    required EnxModule module,
    required String moduleId,
    required String privateId,
  }) async {
    final cleanId = moduleId.trim();
    final cleanPin = privateId.trim();

    if (cleanId.isEmpty || cleanPin.isEmpty) {
      return const ModuleAuthResult(authenticated: false);
    }

    final endpoint = _endpointFor(module);
    if (endpoint == null) {
      // Módulo ainda sem backend de login (Inasx, FreeMarket, ...)
      return const ModuleAuthResult(authenticated: false);
    }

    final body = _bodyFor(
      module: module,
      moduleId: cleanId,
      privateId: cleanPin,
    );

    try {
      final response = await http
          .post(
            Uri.parse(endpoint),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: body,
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        return const ModuleAuthResult(authenticated: false);
      }

      final data = jsonDecode(response.body);
      final success = data['success'] == true || data['status'] == 'ok';

      return ModuleAuthResult(
        authenticated: success,
        sessionCookie: _cookieHeader(response.headers['set-cookie']),
      );
    } catch (_) {
      return const ModuleAuthResult(authenticated: false);
    }
  }

  String? _endpointFor(EnxModule module) {
    switch (module) {
      case EnxModule.pigeon:
        return _pigeonLoginUrl;
      case EnxModule.actionHash:
        return _actionHashLoginUrl;
      case EnxModule.inasx:
        return _inasxLoginUrl;
      case EnxModule.freeMarket:
        return _freemarketLoginUrl;
      default:
        return null;
    }
  }

  Map<String, String> _bodyFor({
    required EnxModule module,
    required String moduleId,
    required String privateId,
  }) {
    switch (module) {
      case EnxModule.pigeon:
        return {
          'action': 'login',
          'pigeon_id': moduleId,
          'pin': privateId,
        };

      case EnxModule.actionHash:
        return {
          'action': 'login',
          'id_act': moduleId,
          'password': privateId,
        };

      case EnxModule.inasx:
        return {
          'action': 'login',
          'id_inx': moduleId,
          'password': privateId,
        };
        
      case EnxModule.freemarket:
        return {
          'action': 'login',
          'id_free': moduleId,
          'password': privateId,
        };
        
      default:
        return {
          'action': 'login',
          'module_id': moduleId,
          'password': privateId,
        };
    }
  }

  String? _cookieHeader(String? setCookie) {
    if (setCookie == null || setCookie.isEmpty) return null;
    final cookies = setCookie
        .split(RegExp(r',\s*(?=[A-Za-z0-9_-]+=)'))
        .map((cookie) => cookie.split(';').first.trim())
        .where((cookie) => cookie.contains('=') && !cookie.startsWith('='))
        .toSet();
    return cookies.isEmpty ? null : cookies.join('; ');
  }
}

// ---------------------------------------------------------
// FALTAVA ESTA CLASSE NO SEU FICHEIRO MODULE_STATE.DART
// ---------------------------------------------------------
class ModuleState extends ChangeNotifier {
  ModuleState(this._repository);

  final ModuleAuthRepository _repository;
  final Set<EnxModule> _unlockedModules = {};
  final Map<EnxModule, String> _moduleIds = {};
  final Map<EnxModule, String> _sessionCookies = {};
  String? _error;

  String? get error => _error;
  int get unlockedCount => _unlockedModules.length;

  bool isUnlocked(EnxModule module) => _unlockedModules.contains(module);
  String? moduleIdFor(EnxModule module) => _moduleIds[module];
  String? sessionCookieFor(EnxModule module) => _sessionCookies[module];

  Future<bool> unlock({
    required EnxModule module,
    required String moduleId,
    required String privateId,
  }) async {
    _error = null;
    if (moduleId.trim().isEmpty || privateId.isEmpty) {
      _error = 'Informe o ID e o PIN do módulo.';
      notifyListeners();
      return false;
    }

    try {
      final result = await _repository.authenticate(
        module: module,
        moduleId: moduleId.trim(),
        privateId: privateId,
      );
      if (!result.authenticated) {
        _error = 'As credenciais de ${module.title} não foram validadas.';
        notifyListeners();
        return false;
      }

      _unlockedModules.add(module);
      _moduleIds[module] = moduleId.trim();
      final cookie = result.sessionCookie;
      if (cookie == null || cookie.isEmpty) {
        _sessionCookies.remove(module);
      } else {
        _sessionCookies[module] = cookie;
      }
      notifyListeners();
      return true;
    } catch (_) {
      _error = 'Não foi possível validar o acesso ao módulo.';
      notifyListeners();
      return false;
    }
  }

  void lock(EnxModule module) {
    _unlockedModules.remove(module);
    _moduleIds.remove(module);
    _sessionCookies.remove(module);
    notifyListeners();
  }

  void clear() {
    _unlockedModules.clear();
    _moduleIds.clear();
    _sessionCookies.clear();
    _error = null;
    notifyListeners();
  }
}
