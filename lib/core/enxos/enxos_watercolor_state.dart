import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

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

  static final _source = Uri.parse(
    'https://tts.enxos.online/s/r2021.php',
  );
  static const _refreshInterval = Duration(seconds: 12);
  static const _popCooldown = Duration(seconds: 60);

  final http.Client _client;
  final FutureOr<String?> Function()? _dttsProvider;
  final FutureOr<String?> Function()? _idPubProvider;

  Timer? _timer;
  Color? _color;
  String? _sourceValue;
  String? _error;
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
  bool get isConnected => _isConnected;
  String? get idPub => _idPub;
  String? get dtts => _dtts;

  static String? _normalize(String? raw) {
    final v = raw?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  void updateSession({String? idPub, String? dtts, bool triggerPopNow = false}) {
    if (_isDisposed) return;

    final nextIdPub = idPub != null ? _normalize(idPub) : _idPub;
    final nextDtts = dtts != null ? _normalize(dtts) : _dtts;

    final sessionChanged = nextIdPub != _idPub || nextDtts != _dtts;
    _idPub = nextIdPub;
    _dtts = nextDtts;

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
      if (value.length < 3) {
        throw const FormatException('Resposta curta demais para definir a cor.');
      }

      final suffix = value.substring(value.length - 3);
      final parsedColor = int.tryParse('FF$suffix$suffix', radix: 16);
      if (parsedColor == null) {
        throw const FormatException(
          'Os três últimos caracteres da resposta não formam uma cor hexadecimal.',
        );
      }

      _color = Color(parsedColor);
      _sourceValue = value;
      _isConnected = true;
      _error = null;
    } catch (error) {
      _isConnected = false;
      _error = error.toString();
    } finally {
      _isRefreshing = false;
      if (!_isDisposed) notifyListeners();
    }

    // Heartbeat silencioso do PoP: nunca interfere no estado visual do watercolor.
    unawaited(sendSilentPopHeartbeat());
  }

  Future<void> sendSilentPopHeartbeat({bool force = false}) async {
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
      final resolvedDtts =
          _normalize(await _dttsProvider?.call()) ?? _dtts;

      if (resolvedIdPub == null || resolvedDtts == null) {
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
          }
        } catch (_) {
          // Ignora resposta não-JSON no modo silencioso.
        }
      }
    } catch (_) {
      // Silencioso de propósito: não propaga erro para o watercolor.
    } finally {
      _isPopSending = false;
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
