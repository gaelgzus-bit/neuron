import 'dart:convert';

import 'package:http/http.dart' as http;

class NewsApi {
  NewsApi({
    required this.baseUrl,
    required this.token,
    required this.watercolor,
    this.idPub,
  });

  final String baseUrl;
  final String token;
  final String watercolor;
  final String? idPub;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-EnX-Token': token,
        'X-WATERCOLOR': watercolor,
        if (idPub != null && idPub!.isNotEmpty) 'X-ID-PUB': idPub!,
      };

  Map<String, dynamic> _decodeBody(http.Response res) {
    final body = res.body.trim();
    if (body.isEmpty) {
      throw StateError('n1319 vazio HTTP ${res.statusCode}');
    }
    if (body.startsWith('<!') || body.startsWith('<html')) {
      throw StateError(
        'n1319 devolveu HTML (arquivo ausente ou path errado) HTTP ${res.statusCode}',
      );
    }
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {
      throw StateError(
        'n1319 não-JSON HTTP ${res.statusCode}: '
        '${body.length > 80 ? body.substring(0, 80) : body}',
      );
    }
    throw StateError('n1319 resposta inválida HTTP ${res.statusCode}');
  }

  Future<List<NewsItem>> listNews({int limit = 20}) async {
    final res = await http
        .post(
          Uri.parse(baseUrl),
          headers: _headers,
          body: jsonEncode({
            'action': 'list_news',
            'limit': limit,
            if (idPub != null) 'id_pub': idPub,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final map = _decodeBody(res);
    if (map['status'] != 'success') {
      throw StateError(
        map['message']?.toString() ??
            'list_news falhou HTTP ${res.statusCode}',
      );
    }
    final data = map['data'];
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => NewsItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<NewsOpenResult> openNews(String id) async {
    final res = await http
        .post(
          Uri.parse(baseUrl),
          headers: _headers,
          body: jsonEncode({
            'action': 'open_news',
            'id': int.tryParse(id) ?? id,
            if (idPub != null) 'id_pub': idPub,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final map = _decodeBody(res);
    if (map['status'] != 'success') {
      throw StateError(
        map['message']?.toString() ??
            'open_news falhou HTTP ${res.statusCode}',
      );
    }
    return NewsOpenResult(
      item: NewsItem.fromJson(
        Map<String, dynamic>.from(map['data'] as Map? ?? {}),
      ),
      badgeQueued: map['badge_queued'] == true,
      already: map['already'] == true,
      planted: map['planted']?.toString(),
    );
  }
}

class NewsItem {
  NewsItem({
    required this.id,
    required this.imageUrl,
    required this.author,
    required this.body,
    required this.timestamp,
    this.verified = 0,
    this.planted,
    this.claimed = false,
    this.postId,
  });

  final String id;
  final String imageUrl;
  final String author;
  final String body;
  final DateTime timestamp;
  final int verified;
  final String? planted;
  final bool claimed;
  final String? postId;

  factory NewsItem.fromJson(Map<String, dynamic> j) {
    final created = j['created_at']?.toString();
    return NewsItem(
      id: '${j['id'] ?? ''}',
      imageUrl: '${j['image_url'] ?? ''}',
      author: '${j['author'] ?? j['author_name'] ?? ''}',
      body: '${j['body'] ?? j['quote'] ?? ''}',
      timestamp: created != null && created.isNotEmpty
          ? (DateTime.tryParse(created.replaceFirst(' ', 'T')) ??
              DateTime.now())
          : DateTime.now(),
      verified: int.tryParse('${j['verified'] ?? 0}') ?? 0,
      planted: j['planted']?.toString(),
      claimed: j['claimed'] == true,
      postId: j['post_id']?.toString(),
    );
  }

  String get quote => body;
}

class NewsOpenResult {
  NewsOpenResult({
    required this.item,
    required this.badgeQueued,
    required this.already,
    this.planted,
  });

  final NewsItem item;
  final bool badgeQueued;
  final bool already;
  final String? planted;
}
