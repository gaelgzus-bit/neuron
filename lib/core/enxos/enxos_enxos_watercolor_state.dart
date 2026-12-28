import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Watercolor + PoP heartbeat.
///
/// O host tts.enxos.online está com nginx bloqueando POST (405) em /s/*.
/// Por isso o pop_heartbeat vai por GET (query string), que o r2021.php já aceita.
class EnxosWatercolorState extends ChangeNotifier {
  EnxosWatercolorState({
    http.Client? client,
    String? idPub,
    String? watercolor,
    FutureOr<String?> Function()? watercolorProvider,
    FutureOr<String?> Function()? idPubProvider,
  })  : _client = client ?? http.Client(),
        _idPub = _normalize(idPub),
        _watercolor = _normalize(watercolor),
        _watercolorProvider = watercolorProvider,
        _idPubProvider = idPubProvider;

  static final _source = Uri.parse('https://tts.enxos.online/s/r2021.php');
  static const _refreshInterval = Duration(seconds: 12);
  static const _popCooldown = Duration(seconds: 55);

  final http.Client _client;
  final FutureOr<String?> Function()? _watercolorProvider;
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
  String? _watercolor;
  DateTime? _lastPopSentAt;

  Color? get color => _color;
  String? get sourceValue => _sourceValue;
  String? get error => _error;
  String? get lastPopMessage => _lastPopMessage;
  bool get isConnected => _isConnected;
  String? get idPub => _idPub;
  String? get watercolor => _watercolor;

  static String? _normalize(String? raw) {
    final v = raw?.trim();
    if (v == null || v.isEmpty) return null;
    if (v == '...' || v.toLowerCase() == 'erro') return null;
    if (v.startsWith('<!DOCTYPE') ||
        v.startsWith('<!doctype') ||
        v.startsWith('<html')) {
      return null;
    }
    return v;
  }

  void updateSession({
    String? idPub,
    String? watercolor,
    bool triggerPopNow = false,
  }) {
    if (_isDisposed) return;

    final nextIdPub = idPub != null ? _normalize(idPub) : _idPub;
    final nextWatercolor =
        watercolor != null ? _normalize(watercolor) : _watercolor;

    final sessionChanged =
        (idPub != null && nextIdPub != _idPub) ||
        (watercolor != null && nextWatercolor != _watercolor);

    if (idPub != null) _idPub = nextIdPub;
    if (watercolor != null) _watercolor = nextWatercolor;

    if (sessionChanged) {
      _lastPopSentAt = null;
    }

    if (triggerPopNow && !_isDisposed) {
      unawaited(sendSilentPopHeartbeat(force: true));
    }
  }
  /// Chamado ao sair da conta: para de creditar PoP para o id_pub anterior.
  void clearSession() {
    _idPub = null;
    _lastPopSentAt = null;
    _lastPopMessage = null;
  }

  void start() {
    if (_timer != null || _isDisposed) return;
    unawaited(refresh());
    _timer = Timer.periodic(_refreshInterval, (_) => unawaited(refresh()));
  }

  Future<void> refresh() async {
    if (_isRefreshing || _isDisposed) return;
    _isRefreshing = true;

    String? freshWatercolor;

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
          'Resposta inválida (WAF/HTML ou watercolor curto).',
        );
      }

      final suffix = normalized.substring(normalized.length - 3);
      final parsedColor = int.tryParse('FF$suffix$suffix', radix: 16);
      if (parsedColor == null) {
        throw const FormatException(
          'Os três últimos caracteres não formam cor hexadecimal.',
        );
      }

      freshWatercolor = normalized;
      _watercolor = normalized;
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

    unawaited(sendSilentPopHeartbeat(preferWatercolor: freshWatercolor));
  }

  Future<void> sendSilentPopHeartbeat({
    bool force = false,
    String? preferWatercolor,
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
      final fromProvider = _normalize(await _watercolorProvider?.call());
      final resolvedWatercolor =
          _normalize(preferWatercolor) ?? _watercolor ?? fromProvider;

      if (resolvedIdPub == null || resolvedWatercolor == null) {
        _lastPopMessage = 'pop pulado: id_pub=${resolvedIdPub ?? "null"} '
            'watercolor=${resolvedWatercolor ?? "null"}';
        return;
      }

      _idPub = resolvedIdPub;
      _watercolor = resolvedWatercolor;

      // GET de propósito: nginx neste host devolve 405 em POST /s/*
      final uri = _source.replace(
        queryParameters: {
          'action': 'pop_heartbeat',
          'id_pub': resolvedIdPub,
          'watercolor': resolvedWatercolor,
        },
      );

      final response = await _client
          .get(
            uri,
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 6));

      final body = response.body.trim();

      if (body.startsWith('<!DOCTYPE') ||
          body.startsWith('<!doctype') ||
          body.startsWith('<html')) {
        _lastPopMessage =
            'pop bloqueado por WAF/HTML (HTTP ${response.statusCode})';
        return;
      }

      if (response.statusCode == 200) {
        try {
          final decoded = jsonDecode(body);
          if (decoded is Map && decoded['success'] == true) {
            _lastPopSentAt = DateTime.now();
            final recorded = decoded['recorded'] == true;
            final remaining = decoded['cooldown_remaining'];
            _lastPopMessage = recorded
                ? 'pop gravado count=${decoded['pop_count']}'
                : 'pop cooldown ${remaining}s (já tinha registro)';
            final serverWatercolor =
                _normalize(decoded['watercolor']?.toString());
            if (serverWatercolor != null) _watercolor = serverWatercolor;
            return;
          }
          _lastPopMessage =
              'pop recusado: ${decoded is Map ? decoded['message'] : body}';
        } catch (_) {
          _lastPopMessage =
              'pop não-JSON (action ignorada?): ${body.length > 40 ? body.substring(0, 40) : body}';
        }
        return;
      }

      if (response.statusCode == 401) {
        _lastPopSentAt = null;
        _lastPopMessage =
            'pop 401: watercolor inválida — retry no próximo ciclo';
        return;
      }

      _lastPopMessage = 'pop HTTP ${response.statusCode}: $body';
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
