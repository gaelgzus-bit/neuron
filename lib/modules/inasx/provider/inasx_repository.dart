import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/inasx_models.dart';

abstract class InasxRepository {
  Future<InasxSnapshot> fetchInasxSnapshot();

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

  Future<String> resolveIdInx(String idPub);

  Future<Map<String, dynamic>> createFmOrder({
    required String fmExt,
    required String inasxExt,
    required String idaction,
    required String value,
    String buyer = '',
    String seller = '',
    String kind = 'objah',
    String deliverTo = '',
    String giftPost = '',
  });

  Future<Map<String, dynamic>> getFmOrder(String fmExt);
}

class CacheInasxRepository implements InasxRepository {
  CacheInasxRepository({
    required this.cookie,
    this.endpointUrl = 'https://tts.enxos.online/f/i1319.php',
  });

  final String? Function() cookie;
  final String endpointUrl;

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
      throw StateError(
        'Falha ao carregar cache Inasx (${response.statusCode}): ${response.body}',
      );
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
      throw StateError(
        'Falha ao registrar movimentação Inasx (${response.statusCode}): ${response.body}',
      );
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
      throw StateError(
        'Falha ao registrar mineração Inasx (${response.statusCode}): ${response.body}',
      );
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

  @override
  Future<String> resolveIdInx(String idPub) async {
    final clean = idPub.trim();
    if (clean.isEmpty) {
      throw StateError('id_pub do vendedor ausente.');
    }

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
      final message = decoded is Map
          ? '${decoded['message'] ?? 'Não foi possível resolver o vendedor'}'
          : 'Não foi possível resolver o vendedor';
      throw StateError(message);
    }

    final idInx = '${decoded['id_inx'] ?? ''}'.trim();
    if (idInx.isEmpty) {
      throw StateError('id_inx vazio na resposta.');
    }
    return idInx;
  }

  @override
  Future<Map<String, dynamic>> createFmOrder({
    required String fmExt,
    required String inasxExt,
    required String idaction,
    required String value,
    String buyer = '',
    String seller = '',
    String kind = 'objah',
    String deliverTo = '',
    String giftPost = '',
  }) async {
    final cleanBuyer = buyer.trim();
    if (!RegExp(r'^\d{12}$').hasMatch(cleanBuyer)) {
      throw StateError('buyer ausente: id_pub de 12 dígitos.');
    }
    final cleanDeliverTo = deliverTo.trim();
    final cleanGiftPost = giftPost.trim();
    final parsedGiftPost = int.tryParse(cleanGiftPost);
    final isGift = cleanDeliverTo.isNotEmpty || cleanGiftPost.isNotEmpty;
    if (isGift && !RegExp(r'^\d{12}$').hasMatch(cleanDeliverTo)) {
      throw StateError('id_pub do presenteado deve ter 12 dígitos.');
    }
    if (isGift && (parsedGiftPost == null || parsedGiftPost <= 0)) {
      throw StateError('id_post do presente deve ser positivo.');
    }

    final response = await http
        .post(
          Uri.parse(endpointUrl),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': _requireSession(),
          },
          body: {
            'action': 'create_fm_order',
            'fm_ext': fmExt.trim(),
            'inasx_ext': inasxExt.trim(),
            'idaction': idaction.trim(),
            'value': value.trim(),
            'buyer': cleanBuyer,
            'seller': seller.trim(),
            'kind': kind.trim().isEmpty ? 'objah' : kind.trim(),
            if (cleanGiftPost.isNotEmpty) 'deliver_to': cleanDeliverTo,
            if (cleanGiftPost.isNotEmpty) 'id_post': cleanGiftPost,
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw StateError('Falha ao criar a ordem (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw StateError('Resposta inválida ao criar a ordem');
    }
    if (decoded['success'] != true) {
      throw StateError('${decoded['message'] ?? 'Falha ao criar a ordem'}');
    }
    return Map<String, dynamic>.from(decoded);
  }

  @override
  Future<Map<String, dynamic>> getFmOrder(String fmExt) async {
    final response = await http
        .post(
          Uri.parse(endpointUrl),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': _requireSession(),
          },
          body: {'action': 'get_fm_order', 'fm_ext': fmExt.trim()},
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw StateError('Falha ao consultar a ordem (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['success'] != true) {
      throw StateError(
        '${decoded is Map ? decoded['message'] : 'Resposta inválida'}',
      );
    }
    final order = decoded['order'];
    return order is Map
        ? Map<String, dynamic>.from(order)
        : <String, dynamic>{};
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
}
