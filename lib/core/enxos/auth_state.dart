import 'package:flutter/foundation.dart';

import 'auth_repository.dart';
import 'enxos_biometric_auth.dart';
import 'enxos_session_store.dart';

/// Opcional: evita import circular se o watercolor ficar noutro pacote.
/// No main/provider passa:
///   onSessionChanged: (idPub, signedIn) {
///     watercolor.updateSession(idPub: idPub, triggerPopNow: signedIn);
///   }
typedef EnxosAuthSessionHook = void Function({
  String? publicId,
  bool signedIn,
});

class AuthState extends ChangeNotifier {
  AuthState(
    this._repository, {
    EnxosSessionStore? sessionStore,
    EnxosBiometricAuth? biometricAuth,
    EnxosAuthSessionHook? onSessionChanged,
  }) : _sessionStore = sessionStore ?? EnxosSessionStore(),
       _biometricAuth = biometricAuth ?? EnxosBiometricAuth(),
       _onSessionChanged = onSessionChanged;

  final EnxosAuthRepository _repository;
  final EnxosSessionStore _sessionStore;
  final EnxosBiometricAuth _biometricAuth;
  final EnxosAuthSessionHook? _onSessionChanged;

  bool _isAuthenticated = false;
  bool _isLoading = false;
  bool _isRestoringBiometricSession = false;
  bool _biometricStateRestored = false;
  bool _biometricsEnabled = false;
  bool _canUnlockWithBiometrics = false;
  bool _isBiometricBusy = false;
  String? _publicId;
  String? _tokenPortao;
  Map<String, dynamic>? _subModules;
  String? _error;
  String? _biometricError;
  Future<void>? _restoreTask;

  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  bool get isRestoringBiometricSession => _isRestoringBiometricSession;
  bool get biometricsEnabled => _biometricsEnabled;
  bool get canUnlockWithBiometrics => _canUnlockWithBiometrics;
  bool get isBiometricBusy => _isBiometricBusy;
  String? get publicId => _publicId;
  String? get tokenPortao => _tokenPortao;
  Map<String, dynamic>? get subModules => _subModules;
  String? get error => _error;
  String? get biometricError => _biometricError;

  void _pushWatercolorSession({required bool signedIn}) {
    final hook = _onSessionChanged;
    if (hook == null) return;
    try {
      hook(
        publicId: signedIn ? _publicId : null,
        signedIn: signedIn,
      );
    } catch (_) {
      // Watercolor não pode derrubar o login.
    }
  }

  Future<bool> signIn({
    required String publicId,
    required String privateId,
  }) async {
    await restoreBiometricSession();
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _repository.authenticate(
        publicId: publicId.trim(),
        privateId: privateId,
      );

      _isAuthenticated = result.authenticated;
      _error = result.message;
      if (result.authenticated) {
        _publicId = publicId.trim();
        _tokenPortao = result.tokenPortao;
        _subModules = result.modules;
        await _persistSignedInSession();
        // PoP / watercolor: id_pub disponível agora
        _pushWatercolorSession(signedIn: true);
      } else {
        _publicId = null;
        _tokenPortao = null;
        _subModules = null;
        _canUnlockWithBiometrics = false;
        _pushWatercolorSession(signedIn: false);
      }
      return result.authenticated;
    } catch (_) {
      _isAuthenticated = false;
      _publicId = null;
      _tokenPortao = null;
      _subModules = null;
      _canUnlockWithBiometrics = false;
      _error = 'Não foi possível validar a sessão. Tente novamente.';
      _pushWatercolorSession(signedIn: false);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> restoreBiometricSession() {
    if (_biometricStateRestored) return Future<void>.value();
    return _restoreTask ??= _restoreBiometricSession();
  }

  Future<void> _restoreBiometricSession() async {
    _isRestoringBiometricSession = true;
    notifyListeners();
    try {
      _biometricsEnabled = await _sessionStore.readBiometricsEnabled();
      final session = await _sessionStore.readSession();
      _canUnlockWithBiometrics =
          _biometricsEnabled &&
          session != null &&
          await _biometricAuth.isAvailable();
    } catch (_) {
      _canUnlockWithBiometrics = false;
      _biometricError =
          'Não foi possível preparar o desbloqueio biométrico.';
    } finally {
      _isRestoringBiometricSession = false;
      _biometricStateRestored = true;
      notifyListeners();
    }
  }

  Future<bool> unlockWithBiometrics() async {
    if (!_canUnlockWithBiometrics || _isBiometricBusy) return false;
    _isBiometricBusy = true;
    _biometricError = null;
    notifyListeners();

    try {
      final authenticated = await _biometricAuth.authenticate(
        reason: 'Desbloqueie sua sessão global enxOS.',
      );
      if (!authenticated) return false;

      final session = await _sessionStore.readSession();
      if (session == null) {
        _canUnlockWithBiometrics = false;
        _biometricError =
            'A sessão local não está mais disponível. Entre com sua senha.';
        return false;
      }

      _restoreSession(session);
      // Biometria também precisa alimentar o PoP
      _pushWatercolorSession(signedIn: true);
      return true;
    } catch (_) {
      _biometricError =
          'Não foi possível desbloquear a sessão. Entre com sua senha.';
      return false;
    } finally {
      _isBiometricBusy = false;
      notifyListeners();
    }
  }

  Future<bool> setBiometricsEnabled(bool enabled) async {
    if (_isBiometricBusy) return false;
    _isBiometricBusy = true;
    _biometricError = null;
    notifyListeners();

    try {
      if (!enabled) {
        await _sessionStore.writeBiometricsEnabled(false);
        _biometricsEnabled = false;
        _canUnlockWithBiometrics = false;
        await _sessionStore.clearSession();
        return true;
      }

      if (!_isAuthenticated) {
        _biometricError = 'Entre no enxOS antes de ativar a biometria.';
        return false;
      }
      if (_tokenPortao == null || _tokenPortao!.trim().isEmpty) {
        _biometricError =
            'A API não forneceu um token de sessão seguro para este dispositivo.';
        return false;
      }
      if (!await _biometricAuth.isAvailable()) {
        _biometricError = 'Este aparelho não tem biometria disponível.';
        return false;
      }

      final confirmed = await _biometricAuth.authenticate(
        reason: 'Confirme sua identidade para ativar a biometria no enxOS.',
      );
      if (!confirmed) {
        _biometricError = 'A confirmação biométrica foi cancelada ou falhou.';
        return false;
      }

      final session = EnxosLocalSession(
        publicId: _publicId ?? '',
        tokenPortao: _tokenPortao!,
        modules: _subModules,
      );
      await _sessionStore.saveSession(session);
      await _sessionStore.writeBiometricsEnabled(true);
      _biometricsEnabled = true;
      _canUnlockWithBiometrics = true;
      return true;
    } catch (_) {
      _biometricError =
          'Não foi possível salvar a preferência biométrica com segurança.';
      return false;
    } finally {
      _isBiometricBusy = false;
      notifyListeners();
    }
  }

  Future<void> _persistSignedInSession() async {
    final token = _tokenPortao?.trim();
    try {
      if (token == null || token.isEmpty) {
        await _sessionStore.clearSession();
        _canUnlockWithBiometrics = false;
        return;
      }

      await _sessionStore.saveSession(
        EnxosLocalSession(
          publicId: _publicId ?? '',
          tokenPortao: token,
          modules: _subModules,
        ),
      );
      _canUnlockWithBiometrics =
          _biometricsEnabled && await _biometricAuth.isAvailable();
    } catch (_) {
      _canUnlockWithBiometrics = false;
      _biometricError =
          'A sessão entrou, mas não pôde ser guardada para uso biométrico.';
    }
  }

  void _restoreSession(EnxosLocalSession session) {
    _isAuthenticated = true;
    _publicId = session.publicId;
    _tokenPortao = session.tokenPortao;
    _subModules = session.modules;
    _error = null;
  }

  Future<void> signOut() async {
    _isAuthenticated = false;
    _publicId = null;
    _tokenPortao = null;
    _subModules = null;
    _error = null;
    _canUnlockWithBiometrics = false;
    _biometricError = null;
    _pushWatercolorSession(signedIn: false);
    notifyListeners();
    try {
      await _sessionStore.clearSession();
    } catch (_) {
      _biometricsEnabled = false;
      try {
        await _sessionStore.writeBiometricsEnabled(false);
      } catch (_) {
        // A falha ao limpar a sessão ainda encerra o acesso em memória.
      }
      _biometricError = 'Não foi possível limpar a sessão biométrica local.';
      notifyListeners();
    }
  }
}
