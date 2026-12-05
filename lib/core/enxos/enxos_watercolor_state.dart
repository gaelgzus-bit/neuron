import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Watercolor + PoP heartbeat.
///
/// Fluxo:
/// 1) GET r2021.php → texto do dtts atual (fonte da cor)
/// 2) Após o GET, _dtts é sincronizado com o corpo da resposta
/// 3) POST action=pop_heartbeat com esse mesmo dtts + id_pub
///
/// O bug antigo era pintar a cor com o dtts novo e mandar o pop com o dtts velho.
class EnxosWatercolorState extends ChangeNotifier {
  EnxosWatercolorState({
    http.Client? client,
    String? idPub,
    String? dtts,
    FutureOr<String?> Function()? dttsProvider,
    FutureOr<String?> Function()? idPubProvider,
  })  : _client = client ?? http.Client(),
        _idPub = _normalize(idPub),
        _dtts = _normalize(dtts),
        _dttsProvider = dttsProvider,
        _idPubProvider = idPubProvider;

  static final _source = Uri.parse('https://tts.enxos.online/s/r2021.php');
  static const _refreshInterval = Duration(seconds: 12);
  static const _popCooldown = Duration(seconds: 55);

  final http.Client _client;
  final FutureOr<String?> Function()? _dttsProvider;
  final FutureOr<String?> Function()? _idPubProvider;

  Timer? _timer;
  Color? _color;
  String? _sourceValue;
  String? _error;
  String? _lastPopMessage;
  bool _isConnected = false;
  bool _isRefreshing = false;
  bool _isPopSending = false;
  bool _isDisposed = false;

  String? _idPub;
  String? _dtts;
  DateTime? _lastPopSentAt;

  Color? get color => _color;
  String? get sourceValue => _sourceValue;
  String? get error => _error;
  String? get lastPopMessage => _lastPopMessage;
  bool get isConnected => _isConnected;
  String? get idPub => _idPub;
  String? get dtts => _dtts;

  static String? _normalize(String? raw) {
    final v = raw?.trim();
    if (v == null || v.isEmpty) return null;
    if (v == '...' || v.toLowerCase() == 'erro') return null;
    return v;
  }

  void updateSession({
    String? idPub,
    String? dtts,
    bool triggerPopNow = false,
  }) {
    if (_isDisposed) return;

    final nextIdPub = idPub != null ? _normalize(idPub) : _idPub;
    final nextDtts = dtts != null ? _normalize(dtts) : _dtts;

    final sessionChanged = nextIdPub != _idPub || nextDtts != _dtts;
    _idPub = nextIdPub;
    // Não sobrescreve dtts fresco do GET com um provider atrasado,
    // a menos que o caller mande explicitamente um dtts não-nulo.
    if (dtts != null) {
      _dtts = nextDtts;
    }
    if (idPub != null) {
      _idPub = nextIdPub;
    }

    if (sessionChanged) {
      _lastPopSentAt = null;
    }

    if (triggerPopNow && !_isDisposed) {
      unawaited(sendSilentPopHeartbeat(force: true));
    }
  }

  void start() {
    if (_timer != null || _isDisposed) return;
    unawaited(refresh());
    _timer = Timer.periodic(_refreshInterval, (_) => unawaited(refresh()));
  }

  Future<void> refresh() async {
    if (_isRefreshing || _isDisposed) return;
    _isRefreshing = true;

    String? freshDtts;

    try {
      final response = await _client
          .get(_source)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        throw http.ClientException(
          'A fonte de cor respondeu com HTTP ${response.statusCode}.',
          _source,
        );
      }

      final value = response.body.trim();
      final normalized = _normalize(value);
      if (normalized == null || normalized.length < 3) {
        throw const FormatException(
          'Resposta curta demais ou inválida para definir a cor.',
        );
      }

      final suffix = normalized.substring(normalized.length - 3);
      final parsedColor = int.tryParse('FF$suffix$suffix', radix: 16);
      if (parsedColor == null) {
        throw const FormatException(
          'Os três últimos caracteres da resposta não formam uma cor hexadecimal.',
        );
      }

      // Fonte da verdade do dtts para o pop: o próprio GET.
      freshDtts = normalized;
      _dtts = normalized;
      _color = Color(parsedColor);
      _sourceValue = normalized;
      _isConnected = true;
      _error = null;
    } catch (error) {
      _isConnected = false;
      _error = error.toString();
    } finally {
      _isRefreshing = false;
      if (!_isDisposed) notifyListeners();
    }

    // Heartbeat com o dtts que acabou de vir do servidor.
    unawaited(sendSilentPopHeartbeat(preferDtts: freshDtts));
  }

  Future<void> sendSilentPopHeartbeat({
    bool force = false,
    String? preferDtts,
  }) async {
    if (_isPopSending || _isDisposed) return;

    final now = DateTime.now();
    if (!force &&
        _lastPopSentAt != null &&
        now.difference(_lastPopSentAt!) < _popCooldown) {
      return;
    }

    _isPopSending = true;
    try {
      final resolvedIdPub =
          _normalize(await _idPubProvider?.call()) ?? _idPub;

      // Ordem: dtts do GET atual → provider → cache local.
      final fromProvider = _normalize(await _dttsProvider?.call());
      final resolvedDtts =
          _normalize(preferDtts) ?? _dtts ?? fromProvider;

      if (resolvedIdPub == null || resolvedDtts == null) {
        _lastPopMessage = 'pop pulado: falta id_pub ou dtts';
        return;
      }

      _idPub = resolvedIdPub;
      _dtts = resolvedDtts;

      final uri = _source.replace(
        queryParameters: {
          ..._source.queryParameters,
          'action': 'pop_heartbeat',
        },
      );

      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
              'Accept': 'application/json',
              'X-DTTS': resolvedDtts,
            },
            body: {
              'action': 'pop_heartbeat',
              'id_pub': resolvedIdPub,
              'dtts': resolvedDtts,
            },
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['success'] == true) {
            _lastPopSentAt = DateTime.now();
            final recorded = decoded['recorded'] == true;
            final remaining = decoded['cooldown_remaining'];
            _lastPopMessage = recorded
                ? 'pop ok (count=${decoded['pop_count']})'
                : 'pop cooldown (${remaining}s)';
            // Servidor pode ecoar o dtts vigente.
            final serverDtts = _normalize(decoded['dtts']?.toString());
            if (serverDtts != null) {
              _dtts = serverDtts;
            }
            return;
          }
          _lastPopMessage =
              'pop recusado: ${decoded is Map ? decoded['message'] : response.body}';
        } catch (_) {
          _lastPopMessage = 'pop resposta não-JSON';
        }
        return;
      }

      // 401 = dtts velho → força próximo ciclo sem cooldown local.
      if (response.statusCode == 401) {
        _lastPopSentAt = null;
        _lastPopMessage = 'pop 401: dtts inválida';
        return;
      }

      _lastPopMessage = 'pop HTTP ${response.statusCode}';
    } catch (e) {
      _lastPopMessage = 'pop erro: $e';
    } finally {
      _isPopSending = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    _client.close();
    super.dispose();
  }
}
