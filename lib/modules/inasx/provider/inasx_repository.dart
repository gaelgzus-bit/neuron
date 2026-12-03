import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/inasx_models.dart';

abstract class InasxRepository {
  Future<String> resolveIdInx(String idPub);

  Future<void> submitTransfer({
    required String idInasx,
    required String peerId,
    required String amount,
    required String txType,
  });

  Future<void> recordMine({
    required String targetId,
    required String actionHash,
    required String clientSeed,
    required String reward,
    String status,
  });
}

class CacheInasxRepository implements InasxRepository {
  CacheInasxRepository({
    required this.cookie,
    this.endpointUrl = 'https://tts.enxos.online/f/i1319.php',
  });

  final String? Function() cookie;
  final String endpointUrl;

  @override
Future<String> resolveIdInx(String idPub) async {
  final clean = idPub.trim();
  if (clean.isEmpty) {
    throw StateError('id_pub do vendedor ausente.');
  }

  // Já parece id_inasx (mais longo que id_pub de 12)
  if (clean.length > 12) {
    return clean;
  }

  final response = await http
      .post(
        Uri.parse(endpointUrl),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Cookie': _requireSession(),
        },
        body: {
          'action': 'resolve_id_inx',
          'id_pub': clean,
        },
      )
      .timeout(const Duration(seconds: 20));

  if (response.statusCode != 200) {
    throw StateError(
      'Falha ao resolver id_inx (${response.statusCode}): ${response.body}',
    );
  }

  final decoded = jsonDecode(response.body);
  if (decoded is! Map || decoded['success'] != true) {
    throw StateError(
      '${decoded is Map ? decoded['message'] : null ?? 'Não foi possível resolver o vendedor'}',
    );
  }

  final idInx = '${decoded['id_inx'] ?? ''}'.trim();
  if (idInx.isEmpty) {
    throw StateError('id_inx vazio na resposta.');
  }
  return idInx;
}
  @override
  Future<InasxSnapshot> fetchInasxSnapshot() async {
    final session = _requireSession();

    final response = await http
        .post(
          Uri.parse(endpointUrl),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': session,
          },
          body: {'action': 'get_inasx_snapshot'},
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      _throwHttpFailure(response, 'carregar cache Inasx');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw StateError('Resposta inválida do módulo Inasx');
    }
    if (decoded['success'] != true) {
      throw StateError('${decoded['message'] ?? 'Falha ao carregar Inasx'}');
    }

    final uronMap = decoded['uron'] is Map
        ? Map<String, dynamic>.from(decoded['uron'] as Map)
        : null;
    final metricsMap = decoded['metrics'] is Map
        ? Map<String, dynamic>.from(decoded['metrics'] as Map)
        : null;

    final extList = _decodeRowMaps(decoded['ext'])
        .map(InasxExtEntry.fromMap)
        .toList();
    final mineList = _decodeRowMaps(decoded['mine'])
        .map(InasxMineEntry.fromMap)
        .toList();

    return InasxSnapshot(
      profile: uronMap != null ? InasxUronProfile.fromMap(uronMap) : null,
      metrics: metricsMap != null ? InasxMetrics.fromMap(metricsMap) : null,
      extEntries: extList,
      mineEntries: mineList,
    );
  }

  @override
  Future<void> submitTransfer({
    required String idInasx,
    required String peerId,
    required String amount,
    required String txType,
  }) async {
    final cleanId = idInasx.trim();
    final cleanPeer = peerId.trim();
    final cleanAmount = amount.trim();
    final cleanType = txType.trim();

    if (cleanId.isEmpty) {
      throw StateError('Identificador id_inasx ausente.');
    }
    if (cleanPeer.isEmpty) {
      throw StateError('Destino (peer_id) inválido.');
    }
    if (cleanAmount.isEmpty) {
      throw StateError('Valor inválido para movimentação Inasx.');
    }

    final response = await http
        .post(
          Uri.parse(endpointUrl),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': _requireSession(),
          },
          body: {
            'action': 'submit_inx_ext',
            'id_inasx': cleanId,
            'peer_id': cleanPeer,
            'amount': cleanAmount,
            'tx_type': cleanType.isEmpty ? 'transfer' : cleanType,
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      _throwHttpFailure(response, 'registrar movimentação Inasx');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw StateError('Resposta inválida ao registrar movimentação Inasx');
    }
    if (decoded['success'] != true) {
      throw StateError(
        '${decoded['message'] ?? 'Falha ao registrar movimentação Inasx'}',
      );
    }
  }

  @override
  Future<void> recordMine({
    required String targetId,
    required String actionHash,
    required String clientSeed,
    required String reward,
    String status = 'VALIDATED',
  }) async {
    final response = await http
        .post(
          Uri.parse(endpointUrl),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': _requireSession(),
          },
          body: {
            'action': 'record_inx_mine',
            'target_id': targetId.trim(),
            'action_hash': actionHash.trim(),
            'client_seed': clientSeed.trim(),
            'reward': reward.trim(),
            'status': status.trim().isEmpty ? 'VALIDATED' : status.trim(),
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      _throwHttpFailure(response, 'registrar mineração Inasx');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw StateError('Resposta inválida ao registrar mineração Inasx');
    }
    if (decoded['success'] != true) {
      throw StateError(
        '${decoded['message'] ?? 'Falha ao registrar mineração Inasx'}',
      );
    }
  }

    List<Map<String, dynamic>> _decodeRowMaps(dynamic rawList) {
    if (rawList is! List) {
      return const [];
    }
    final result = <Map<String, dynamic>>[];
    for (final item in rawList) {
      if (item is Map) {
        result.add(Map<String, dynamic>.from(item));
      }
    }
    return result;
    }

  String _requireSession() {
    final session = cookie()?.trim();
    if (session == null || session.isEmpty) {
      throw StateError('Sessão do Inasx ausente. Autentique novamente.');
    }
    return session;
  }

  Never _throwHttpFailure(http.Response response, String operation) {
    final details = <String>[];
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final message = decoded['message']?.toString().trim();
        final error = decoded['error']?.toString().trim();
        final file = decoded['file']?.toString().trim();
        final line = decoded['line']?.toString().trim();

        if (message != null && message.isNotEmpty) details.add(message);
        if (error != null && error.isNotEmpty) details.add(error);
        if ((file != null && file.isNotEmpty) ||
            (line != null && line.isNotEmpty)) {
          details.add(
            '${file?.isNotEmpty == true ? file : 'backend'}'
            '${line?.isNotEmpty == true ? ':$line' : ''}',
          );
        }
      }
    } on FormatException {
      // Some gateway errors return HTML or an empty response instead of JSON.
    }

    final suffix = details.isEmpty ? '' : ': ${details.join(' — ')}';
    throw StateError(
      'Falha ao $operation (${response.statusCode})$suffix',
    );
  }
}
