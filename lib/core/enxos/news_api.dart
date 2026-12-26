import 'dart:convert';

import 'package:http/http.dart' as http;

class NewsApi {
  NewsApi({
    required this.baseUrl,
    required this.token,
    required this.dtts,
    this.idPub,
  });

  final String baseUrl;
  final String token;
  final String dtts;
  final String? idPub;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-EnX-Token': token,
        'X-DTTS': dtts,
        if (idPub != null && idPub!.isNotEmpty) 'X-ID-PUB': idPub!,
      };

  Future<List<NewsItem>> listNews({int limit = 20}) async {
    final res = await http.post(
      Uri.parse(baseUrl),
      headers: _headers,
      body: jsonEncode({
        'action': 'list_news',
        'limit': limit,
        if (idPub != null) 'id_pub': idPub,
      }),
    );
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    if (map['status'] != 'success') {
      throw StateError(map['message']?.toString() ?? 'list_news failed');
    }
    final data = map['data'];
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => NewsItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<NewsOpenResult> openNews(String id) async {
    final res = await http.post(
      Uri.parse(baseUrl),
      headers: _headers,
      body: jsonEncode({
        'action': 'open_news',
        'id': int.tryParse(id) ?? id,
        if (idPub != null) 'id_pub': idPub,
      }),
    );
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    if (map['status'] != 'success') {
      throw StateError(map['message']?.toString() ?? 'open_news failed');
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
          ? (DateTime.tryParse(created.replaceFirst(' ', 'T')) ?? DateTime.now())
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
