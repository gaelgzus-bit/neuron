import 'dart:convert';

import 'package:http/http.dart' as http;

abstract class ActionHashRepository {
  Future<ActionHashLists> fetchActionHashRows();

  Future<void> setExecutes({
    required String idaction,
    required String executes,
    String? newOwner,
    bool asGift = false,
    int? giftPost,
    String? giftSource,
  });
}

class ActionHashLists {
  const ActionHashLists({required this.inventory, required this.store});

  final List<Map<String, dynamic>> inventory;
  final List<Map<String, dynamic>> store;
}

class CacheActionHashRepository implements ActionHashRepository {
  CacheActionHashRepository({required this.cookie});

  /// Lê o cookie na hora do pedido (sessão do login AH).
  final String? Function() cookie;

  static const _url = 'https://tts.enxos.online/f/ah1319.php';

  @override
  Future<ActionHashLists> fetchActionHashRows() async {
    final session = _requireSession();

    final response = await http
        .post(
          Uri.parse(_url),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': session,
          },
          body: {'action': 'list_actionhash'},
        )
        .timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) {
      throw StateError('Falha ao listar actionhash (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw StateError('Resposta inválida do ActionHash');
    }
    if (decoded['success'] != true) {
      throw StateError('${decoded['message'] ?? 'Falha ao listar actionhash'}');
    }

    return ActionHashLists(
      inventory: _decodeRows(decoded['data']),
      store: _decodeRows(decoded['store']),
    );
  }

  List<Map<String, dynamic>> _decodeRows(dynamic value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  @override
  Future<void> setExecutes({
    required String idaction,
    required String executes,
    String? newOwner,
    bool asGift = false,
    int? giftPost,
    String? giftSource,
  }) async {
    final cleanIdaction = idaction.trim();
    if (cleanIdaction.isEmpty) {
      throw StateError('idaction ausente para atualizar o obj.ah.');
    }
    if (!const {'use', 'transation', 'burn'}.contains(executes)) {
      throw StateError('Ação inválida para o obj.ah.');
    }

    final body = <String, String>{
      'action': 'set_executes',
      'idaction': cleanIdaction,
      'executes': executes,
    };
    if (executes == 'transation') {
      final owner = newOwner?.trim() ?? '';
      if (!RegExp(r'^\d{12}$').hasMatch(owner)) {
        throw StateError('O novo owner deve ter 12 dígitos.');
      }
      body['new_owner'] = owner;
      if (asGift) {
        body['gift'] = 'true';
        final post = giftPost;
        if (post == null || post <= 0) {
          throw StateError('id_post positivo é obrigatório para um presente.');
        }
        body['gift_post'] = '$post';
        final source = (giftSource ?? 'inventory').trim().toLowerCase();
        body['gift_source'] = source == 'buy' ? 'buy' : 'inventory';
      }
    }

    final response = await http
        .post(
          Uri.parse(_url),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': _requireSession(),
          },
          body: body,
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw StateError('Falha ao atualizar actionhash (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw StateError('Resposta inválida do ActionHash');
    }
    if (decoded['success'] != true) {
      throw StateError('${decoded['message'] ?? 'Falha ao atualizar actionhash'}');
    }
  }

  String _requireSession() {
    final session = cookie()?.trim();
    if (session == null || session.isEmpty) {
      throw StateError('Sessão do ActionHash ausente. Entra com o PIN de novo.');
    }
    return session;
  }
}