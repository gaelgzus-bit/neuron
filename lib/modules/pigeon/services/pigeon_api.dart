import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/pigeon_models.dart';
import 'pigeon_profile_preferences.dart';

/// Cliente do contrato PHP já utilizado pelo Pigeon Web.
class PigeonApi {
  PigeonApi({http.Client? client}) : _client = client ?? http.Client();

  static final Uri _ttsUri = Uri.parse(
    'https://tts.enxos.online/s/sdu1730.php',
  );
  static final Uri _apiUri = Uri.parse(
    'https://pigeon.enxos.online/src/orp0141.php',
  );
  final http.Client _client;
  String? _userId;
  String? _publicId;
  String? _watercolor;
  String? _ownerName;
  PigeonFeedScope? _feedScope;
  String? _sessionCookie;
  bool _disposed = false;

  String? get userId => _userId;

  Future<void> initialize(
    String pigeonId, {
    String? publicId,
    String? sessionCookie,
  }) async {
    final cleanId = pigeonId.trim();
    if (cleanId.isEmpty) {
      throw const PigeonApiException(
        'O ID do módulo Pigeon não foi encontrado.',
      );
    }
    _userId = cleanId;
    final cleanPublicId = publicId?.trim() ?? '';
    _publicId = cleanPublicId.isNotEmpty ? cleanPublicId : cleanId;
    _sessionCookie = sessionCookie;
    await _refreshToken();
  }

  Future<void> dispose() async {
    _disposed = true;
    _client.close();
  }

  Future<List<PigeonConversation>> getInbox() async {
    final response = await _chatGet('get_inbox');
    final rows = _rows(response);
    final byContact = <String, PigeonConversation>{};
    final unreadByContact = <String, int>{};
    final userId = _requireUserId();

    for (final row in rows) {
      final sender = _string(row['id_pru_from']);
      final recipient = _string(row['id_pru_to']);
      if (sender.isEmpty || recipient.isEmpty) continue;
      final contactId = sender == userId ? recipient : sender;
      if (recipient == userId &&
          (row['viewed_to'] == null ||
              _string(row['viewed_to']).isEmpty ||
              _string(row['viewed_to']) == '0000-00-00 00:00:00')) {
        unreadByContact.update(
          contactId,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      if (byContact.containsKey(contactId)) continue;

      final profile = _profileFromRow(
        row,
        id: contactId,
        name: _string(row['name_friend']).isEmpty
            ? contactId
            : _string(row['name_friend']),
      );
      final fromMe = sender == userId;
      final content = _string(row['content']);
      final type = _string(row['type_mail']).toLowerCase();
      final preview = switch (type) {
        'ptt' => 'PTT enviado',
        'image' => 'Imagem',
        _ => content,
      };
      byContact[contactId] =
          PigeonConversation(
              profile: profile,
              lastMessage: fromMe && preview.isNotEmpty
                  ? 'Você: $preview'
                  : preview,
              timeLabel: _conversationTimeLabel(row['created_at']),
            )
            ..latestMessageId = _string(row['id_mail'])
            ..latestMessageIsMine = fromMe;
    }

    for (final entry in byContact.entries) {
      entry.value.unreadCount = unreadByContact[entry.key] ?? 0;
    }
    return byContact.values.toList(growable: false);
  }

  Future<List<PigeonProfile>> getContacts() async {
    final response = await _get('get_contacts');
    return _rows(response)
        .map((row) {
          final id = _string(row['id_friend']);
          final updatedAt = _parseDate(row['updated_at']);
          final online =
              updatedAt != null &&
              DateTime.now().difference(updatedAt).inSeconds < 60;
          return PigeonProfile(
            id: id,
            idPub: _firstValidPublicId([
              row['id_pub'],
              row['id_pub_friend'],
              row['id_pub_author'],
            ]),
            name: _string(row['name_friend']).isEmpty
                ? id
                : _string(row['name_friend']),
            avatarUrl: _assetUrl(_string(row['prof_photo'])),
            verification: _verification(row['prof_verified']),
            isOnline: online,
            lastSeen: _presenceLabel(updatedAt),
            isBlocked: _asInt(row['blocked']) == 1,
          );
        })
        .where((profile) => profile.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<PigeonProfile> getOwnProfile() async {
    final response = await _get('get_profile');
    final data = _map(response['data']);
    final id = _requireUserId();
    final name = _string(data['name']);
    if (name.isNotEmpty) _ownerName = name;
    return PigeonProfile(
      id: id,
      name: _ownerName?.isNotEmpty == true ? _ownerName! : id,
      bio: _string(data['prof_bio']),
      avatarUrl: _assetUrl(_string(data['prof_photo'])),
      verification: _verification(data['prof_verified']),
      isOnline: true,
      showBadges: data['show_badges'] == null ||
          (data['show_badges'] != false && _asInt(data['show_badges']) != 0),
      badges: _badgesFrom(data['badges']),
    );
  }

  Future<PigeonProfile> getContactProfile(PigeonProfile contact) async {
    final responses = await Future.wait<Map<String, dynamic>>([
      _get('get_profile_full', query: {'id_friend': contact.id}),
      _get('get_status', query: {'id_friend': contact.id}),
    ]);
    final response = responses[0];
    final presence = responses[1];
    final profile = _map(response['profile']);
    final data = _map(response['data']);
    final publicName = _string(profile['name']);
    final customName = _string(response['custom_name']);
    final name = customName.isNotEmpty && customName != contact.id
        ? customName
        : publicName;
    final status = _string(presence['label']);
    return PigeonProfile(
      id: contact.id,
      idPub: _firstValidPublicId([
        profile['id_pub'],
        profile['id_pub_author'],
        data['id_pub'],
        data['id_pub_author'],
        response['id_pub'],
        response['id_pub_author'],
        contact.idPub,
      ]),
      name: name.isEmpty ? contact.id : name,
      bio: _string(profile['prof_bio']),
      avatarUrl: _assetUrl(_string(profile['prof_photo'])) ?? contact.avatarUrl,
      verification: _verification(profile['prof_verified']),
      isOnline: status == 'online',
      lastSeen: status.isEmpty || status == 'desconhecido'
          ? 'Status indisponível'
          : status,
      showBadges: profile['show_badges'] == null ||
          (profile['show_badges'] != false &&
              _asInt(profile['show_badges']) != 0),
      badges: _badgesFrom(profile['badges']),
    );
  }

  Future<PigeonProfile> updateProfile({
    required String bio,
    String? photoDataUri,
    required List<PigeonProfileBadge> badges,
    required bool showBadges,
  }) async {
    await _post('update_profile', {
      'bio': bio,
      'photo': photoDataUri,
      'show_badges': showBadges,
      'badges': [
        for (final badge in badges)
          {
            'image_pixel': badge.imagePixel,
            'description': badge.description,
          },
      ],
    });
    return getOwnProfile();
  }

  Future<void> addContact({required String id, String name = ''}) async {
    await _post('add_contact', {
      'id_friend': id.trim(),
      'name_friend': name.trim(),
    });
  }

  Future<void> renameContact({required String id, required String name}) async {
    await _post('rename_friend', {'id_friend': id, 'new_name': name.trim()});
  }

  Future<void> deleteConversation(String contactId) async {
    await _post('delete_chat', {'id_friend': contactId});
  }

  Future<List<PigeonChatMessage>> getMessages(String contactId) async {
    final response = await _chatGet(
      'get_messages',
      query: {'id_friend': contactId},
    );
    final userId = _requireUserId();
    return _rows(response)
        .map((row) {
          final senderId = _string(row['id_pru_from']);
          final viewedTo = _string(row['viewed_to']);
          final type = switch (_string(row['type_mail']).toLowerCase()) {
            'ptt' => PigeonMessageType.ptt,
            'image' => PigeonMessageType.image,
            _ => PigeonMessageType.text,
          };
          return PigeonChatMessage(
            id: _string(row['id_mail']),
            body: _string(row['content']),
            isMine: senderId == userId,
            timeLabel: _relativeTime(row['created_at']),
            isRead:
                senderId == userId &&
                viewedTo.isNotEmpty &&
                viewedTo != '0000-00-00 00:00:00',
            type: type,
            mediaUrl: _assetUrl(_string(row['media_url'])),
          );
        })
        .toList(growable: false);
  }

  Future<void> sendMessage({
    required String to,
    required String content,
  }) async {
    await _chatPost('send_message', {
      'id_to': to,
      'type_mail': 'text',
      'content': content.trim(),
    });
  }

  Future<void> sendImageMessage({
    required String to,
    required String imageDataUri,
  }) async {
    await _chatPost('send_message', {
      'id_to': to,
      'type_mail': 'image',
      'content': '',
      'image': imageDataUri,
    });
  }

  Future<void> sendPttMessage({
    required String to,
    required String filePath,
  }) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const PigeonApiException('O áudio deve ter até 5 MB.');
    }
    await _chatPost('send_message', {
      'id_to': to,
      'type_mail': 'ptt',
      'content': '',
      'audio': base64Encode(bytes),
      'audio_mime': _audioMimeType(filePath),
    });
  }

  String _audioMimeType(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'm4a' || 'mp4' => 'audio/mp4',
      'aac' => 'audio/aac',
      'wav' => 'audio/wav',
      _ => 'audio/webm',
    };
  }

  String? get ownerName => _ownerName;
  PigeonFeedScope? get feedScope => _feedScope;

  Future<List<PigeonFeedPost>> getFeed() async {
    final response = await _get('get_feed');
    if (response['data'] is! List) {
      throw const PigeonApiException(
        'O servidor não retornou a lista de publicações do feed.',
      );
    }
    final serverTotal = _asInt(response['total']);
    if (serverTotal > 0 && (response['data'] as List).isEmpty) {
      throw const PigeonApiException(
        'O servidor encontrou publicações, mas não enviou os dados delas.',
      );
    }
    final ownerName = _string(response['owner_name']);
    if (ownerName.isNotEmpty) _ownerName = ownerName;
    _updateFeedScope(response['feed_scope'] ?? response['scope']);
    return _rows(response)
        .map((row) {
          final authorId = _string(row['id_pru_author']);
          final authorPubId = _firstValidPublicId([
            row['id_pub_author'],
            row['id_pub_autor'],
            row['id_pub'],
            row['author_id_pub'],
          ]);
          return PigeonFeedPost(
            postId: _positiveInt(row['post_id']),
            authorPubId: authorPubId.isEmpty ? null : authorPubId,
            author: PigeonProfile(
              id: authorId,
              idPub: authorPubId.isEmpty ? null : authorPubId,
              name: _string(row['author_name']).isEmpty
                  ? authorId
                  : _string(row['author_name']),
              avatarUrl: _assetUrl(_string(row['prof_photo'])),
              verification: _verification(row['prof_verified']),
            ),
            timeLabel: _relativeTime(row['created_at']),
            content: _string(row['content']),
            likes: _asInt(row['likes_count']),
            comments: _asInt(row['comments_count']),
            imageUrl: _assetUrl(_string(row['media_url'])),
            isLiked: _asInt(row['liked_by_me']) > 0,
            gifts: _giftsFromRow(row),
          );
        })
        .toList(growable: false);
  }

  Future<PigeonFeedScope> setFeedScope(PigeonFeedScope scope) async {
    final response = await _post('set_feed_scope', {'scope': scope.name});
    _updateFeedScope(response['feed_scope']);
    return _feedScope ?? scope;
  }

  void _updateFeedScope(dynamic value) {
    switch (_string(value)) {
      case 'contacts':
        _feedScope = PigeonFeedScope.contacts;
        break;
      case 'global':
        _feedScope = PigeonFeedScope.global;
        break;
    }
  }

  Future<void> createPost(String content, {String? imageDataUri}) async {
    await _post('create_post', {
      'content': content.trim(),
      'image': imageDataUri,
    });
  }

  Future<void> toggleLike(int postId) async {
    await _post('toggle_like', {'id_post': postId});
  }

  Future<void> editPost({required int postId, required String content}) async {
    await _post('edit_post', {'id_post': postId, 'content': content.trim()});
  }

  Future<void> deletePost(int postId) async {
    await _post('delete_post', {'id_post': postId});
  }

  Future<void> reportPost({required int postId, required String reason}) async {
    await _post('report_post', {'id_post': postId, 'reason': reason.trim()});
  }

  /// Presenteia um post. Não envia nome: o servidor só recebe o post e a imagepixel.
  Future<void> giftPost({
  required int postId,
  required String imagePixel,
  String idaction = '',
  String source = 'inventory',
}) async {
  final pixel = imagePixel.trim();
  if (pixel.isEmpty) {
    throw const PigeonApiException('A imagepixel do obj.ah está vazia.');
  }
  await _post('gift_post', {
    'id_post': postId,
    'image_pixel': pixel,
    'idaction': idaction.trim(),
    'source': source == 'buy' ? 'buy' : 'inventory',
  });
  }

  Future<void> sendBeep({
    required String recipientId,
    required String filePath,
  }) async {
    Future<http.Response> send() async {
      final request =
          http.MultipartRequest('POST', await _authorizedUri('send_beep'))
            ..fields['id_to'] = recipientId
            ..files.add(
              await http.MultipartFile.fromPath(
                'audio_file',
                filePath,
                filename: 'pigeon-ptt.m4a',
              ),
            );
      final cookie = _sessionCookie;
      if (cookie != null && cookie.isNotEmpty) {
        request.headers['Cookie'] = cookie;
      }
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      return http.Response.fromStream(streamed);
    }

    var response = await send();
    if (response.statusCode == 403) {
      await _refreshToken();
      response = await send();
    }
    var decoded = _decodeResponse(response);
    if (decoded['code'] == 'PRU_403') {
      await _refreshToken();
      response = await send();
      decoded = _decodeResponse(response);
    }
    if (decoded['status'] == 'error') {
      throw PigeonApiException(
        _string(decoded['message']).isEmpty
            ? 'O serviço Pigeon recusou o envio do áudio.'
            : _string(decoded['message']),
      );
    }
  }

  Future<PigeonBeep?> getNextBeep() async {
    final response = await _get('get_beeps');
    final data = response['data'];
    if (data is! Map) return null;
    final map = Map<String, dynamic>.from(data);
    final id = _asInt(map['id']);
    final url = _assetUrl(_string(map['file_url']));
    if (id <= 0 || url == null) return null;
    return PigeonBeep(id: id, fileUrl: url);
  }

  Future<void> deleteBeep(int beepId) async {
    await _post('delete_beep', {}, query: {'id_beep': '$beepId'});
  }

  Future<List<PigeonPttGroup>> getPttGroups() async {
    final response = await _chatGet('list_groups');
    return _rows(response)
        .map(
          (row) => PigeonPttGroup(
            id: _asInt(row['id']),
            name: _string(row['name']),
            memberCount: _asInt(row['member_count']),
            blocked: _asInt(row['blocked']) == 1,
          ),
        )
        .where((group) => group.id > 0)
        .toList(growable: false);
  }

  Future<void> createPttGroup({
    required String name,
    required List<String> memberIds,
  }) async {
    await _chatPost('create_group', {
      'name': name.trim(),
      'members': memberIds,
    });
  }

  Future<void> addPttGroupMembers({
    required int groupId,
    required List<String> memberIds,
  }) async {
    await _chatPost('add_group_members', {
      'group_id': groupId,
      'members': memberIds,
    });
  }

  Future<void> leavePttGroup(int groupId) async {
    await _chatPost('leave_group', {'group_id': groupId});
  }

  Future<void> blockPttGroup(int groupId, bool blocked) async {
    await _chatPost('block_group', {
      'group_id': groupId,
      'blocked': blocked,
    });
  }

  Future<void> sendGroupPtt({
    required int groupId,
    required String filePath,
  }) async {
    final bytes = await File(filePath).readAsBytes();
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const PigeonApiException('O áudio deve ter até 5 MB.');
    }
    await _chatPost('send_group_ptt', {
      'group_id': groupId,
      'audio': base64Encode(bytes),
      'audio_mime': _audioMimeType(filePath),
    });
  }

  Future<PigeonGroupBeep?> getNextGroupPtt(int groupId) async {
    final response = await _chatGet(
      'next_group_ptt',
      query: {'group_id': '$groupId'},
    );
    final data = _map(response['data']);
    if (data.isEmpty) return null;
    final id = _asInt(data['id']);
    final fileUrl = _assetUrl(_string(data['file_url']));
    if (id <= 0 || fileUrl == null) return null;
    return PigeonGroupBeep(
      id: id,
      groupId: _asInt(data['group_id']),
      senderId: _string(data['id_pru_from']),
      senderName: _string(data['sender_name']),
      fileUrl: fileUrl,
      timeLabel: _relativeTime(data['created_at']),
    );
  }

  Future<void> acknowledgeGroupPtt({
    required int groupId,
    required int beepId,
  }) async {
    await _chatPost('ack_group_ptt', {
      'group_id': groupId,
      'beep_id': beepId,
    });
  }

  Future<Uri> _authorizedUri(
    String action, {
    Map<String, String> query = const {},
  }) async {
    var token = _watercolor;
    if (token == null || token.isEmpty) {
      await _refreshToken();
      token = _watercolor;
    }
    if (token == null || token.isEmpty) {
      throw const PigeonApiException(
        'A sessão Pigeon não retornou um token válido.',
      );
    }
    return _apiUri.replace(
      queryParameters: {
        'action': action,
        'id_pru': _requireUserId(),
        'id_pub': _publicId ?? _requireUserId(),
        'watercolor': token,
        ...query,
      },
    );
  }

  Future<Map<String, dynamic>> _get(
    String action, {
    Map<String, String> query = const {},
  }) async {
    return _authorizedRequest(
      action,
      query: query,
      request: (uri) => _client
          .get(uri, headers: _requestHeaders)
          .timeout(const Duration(seconds: 20)),
    );
  }

  Future<Map<String, dynamic>> _post(
    String action,
    Map<String, dynamic> body, {
    Map<String, String> query = const {},
  }) async {
    return _authorizedRequest(
      action,
      query: query,
      request: (uri) => _client
          .post(
            uri,
            headers: {..._requestHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20)),
    );
  }

  Future<Map<String, dynamic>> _chatGet(
    String action, {
    Map<String, String> query = const {},
  }) async {
    return _authorizedRequest(
      action,
      query: query,
      request: (uri) => _client
          .get(uri, headers: _requestHeaders)
          .timeout(const Duration(seconds: 20)),
    );
  }

  Future<Map<String, dynamic>> _chatPost(
    String action,
    Map<String, dynamic> body,
  ) async {
    return _authorizedRequest(
      action,
      request: (uri) => _client
          .post(
            uri,
            headers: {..._requestHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30)),
    );
  }

  Future<Map<String, dynamic>> _authorizedRequest(
    String action, {
    required Future<http.Response> Function(Uri uri) request,
    Map<String, String> query = const {},
  }) async {
    var response = await request(await _authorizedUri(action, query: query));
    if (response.statusCode == 403) {
      await _refreshToken();
      response = await request(await _authorizedUri(action, query: query));
    }
    var decoded = _decodeResponse(response);
    if (decoded['code'] == 'PRU_403') {
      await _refreshToken();
      response = await request(await _authorizedUri(action, query: query));
      decoded = _decodeResponse(response);
    }
    if (decoded['status'] == 'error') {
      throw PigeonApiException(
        _string(decoded['message']).isEmpty
            ? 'O serviço Pigeon recusou a solicitação.'
            : _string(decoded['message']),
      );
    }
    return decoded;
  }

  Future<void> _refreshToken() async {
    final id = _publicId ?? _requireUserId();
    final uri = _ttsUri.replace(
      queryParameters: {'id_pub': id, 'origin': 'pru'},
    );
    final response = await _client
        .get(uri, headers: _requestHeaders)
        .timeout(const Duration(seconds: 20));
    final data = _decodeResponse(response);
    final keys = data['chaves'];
    if (data['success'] == false ||
        data['session_expired'] == true ||
        keys is! List ||
        keys.isEmpty ||
        keys.first is! Map) {
      throw PigeonApiException(
        _string(data['message']).isEmpty
            ? 'Não foi possível abrir uma sessão segura no Pigeon.'
            : _string(data['message']),
      );
    }
    final token = _string(Map<String, dynamic>.from(keys.first)['token']);
    if (token.isEmpty) {
      throw const PigeonApiException(
        'O serviço de autenticação não retornou o token WATERCOLOR.',
      );
    }
    _watercolor = token;
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var serverMessage = '';
      var diagnostic = '';
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          serverMessage = _string(decoded['message']);
          final rawDiagnostic = decoded['diagnostic'];
          if (rawDiagnostic is Map) {
            diagnostic = rawDiagnostic.entries
                .map((entry) => '${entry.key}=${entry.value}')
                .join(', ');
          }
        }
      } on FormatException {
        serverMessage = '';
      }
      final details = [
        if (serverMessage.isNotEmpty) serverMessage,
        if (diagnostic.isNotEmpty) 'Diagnóstico: $diagnostic',
      ].join(' ');
      throw PigeonApiException(
        details.isEmpty
            ? 'Falha HTTP ${response.statusCode} ao comunicar com o Pigeon.'
            : 'Falha HTTP ${response.statusCode}: $details',
      );
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('Resposta JSON não é um objeto.');
      }
      return Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw const PigeonApiException(
        'O servidor Pigeon retornou uma resposta inválida.',
      );
    }
  }

  List<PigeonPostGift> _giftsFromRow(Map<String, dynamic> row) {
    final raw = row['gifts'] ?? row['gift_pixels'] ?? row['image_pixels'];
    final gifts = <PigeonPostGift>[];
    if (raw is List) {
      for (final item in raw) {
        final gift = _giftFrom(item);
        if (gift != null) gifts.add(gift);
      }
    } else if (raw is String && raw.trim().isNotEmpty) {
      final text = raw.trim();
      if (text.startsWith('[') || text.startsWith('{')) {
        try {
          final decoded = jsonDecode(text);
          if (decoded is List) {
            for (final item in decoded) {
              final gift = _giftFrom(item);
              if (gift != null) gifts.add(gift);
            }
          } else {
            final gift = _giftFrom(decoded);
            if (gift != null) gifts.add(gift);
          }
        } catch (_) {
          final gift = _giftFrom(text);
          if (gift != null) gifts.add(gift);
        }
      } else {
        if (text.contains('|')) {
          final gift = _giftFrom(text);
          if (gift != null) gifts.add(gift);
        } else {
          for (final part in text.split(',')) {
            final gift = _giftFrom(part);
            if (gift != null) gifts.add(gift);
          }
        }
      }
    }
    return gifts;
  }

  PigeonPostGift? _giftFrom(dynamic item) {
    if (item is String) {
      final pixel = item.trim();
      if (pixel.isEmpty) return null;
      return PigeonPostGift(imagePixel: pixel);
    }
    if (item is! Map) return null;
    final map = Map<String, dynamic>.from(item);
    final pixel = _string(
      map['image_pixel'] ?? map['imagepixel'] ?? map['pixel'],
    );
    if (pixel.isEmpty) return null;
    final id = _string(map['id'] ?? map['gift_id'] ?? map['idaction']);
    return PigeonPostGift(
      imagePixel: pixel,
      id: id.isEmpty ? null : id,
    );
  }

  List<Map<String, dynamic>> _rows(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  List<PigeonProfileBadge> _badgesFrom(dynamic value) {
    if (value is! List) return const [];
    final seenPixels = <String>{};
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .map(
          (row) => PigeonProfileBadge(
            imagePixel: _string(row['image_pixel']).trim(),
            description: _string(row['description']).trim(),
          ),
        )
        .where(
          (badge) =>
              badge.imagePixel.isNotEmpty &&
              seenPixels.add(badge.imagePixel.toLowerCase()),
        )
        .toList(growable: false);
  }

  PigeonProfile _profileFromRow(
    Map<String, dynamic> row, {
    required String id,
    required String name,
  }) {
    return PigeonProfile(
      id: id,
      name: name,
      idPub: _string(row['id_pub'] ?? row['id_pub_friend']),
      avatarUrl: _assetUrl(_string(row['prof_photo'])),
      verification: _verification(row['prof_verified']),
    );
  }

  PigeonVerification _verification(dynamic value) => switch (_asInt(value)) {
    1 => PigeonVerification.blue,
    2 => PigeonVerification.system,
    _ => PigeonVerification.none,
  };

  String? _assetUrl(String value) {
    if (value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri != null && uri.hasScheme) {
      return (uri.scheme == 'http' || uri.scheme == 'https') &&
              uri.host.isNotEmpty
          ? value
          : null;
    }
    if (value.startsWith('//')) {
      final absoluteUri = Uri.tryParse('https:$value');
      return absoluteUri?.host.isNotEmpty == true ? 'https:$value' : null;
    }
    return 'https://pigeon.enxos.online/${value.replaceFirst(RegExp(r'^/+'), '')}';
  }

  DateTime? _parseDate(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    final text = value.trim();
    final parsed = DateTime.tryParse(text.replaceFirst(' ', 'T'));
    if (parsed != null) return parsed;
    final formatted = RegExp(
      r'^(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2})$',
    ).firstMatch(text);
    if (formatted == null) return null;
    return DateTime(
      int.parse(formatted[3]!),
      int.parse(formatted[2]!),
      int.parse(formatted[1]!),
      int.parse(formatted[4]!),
      int.parse(formatted[5]!),
    );
  }

  String _presenceLabel(DateTime? lastSeen) {
    if (lastSeen == null) return 'Status indisponível';
    final seconds = DateTime.now().difference(lastSeen).inSeconds;
    if (seconds < 60) return 'Online';
    if (seconds < 3600) return 'há ${seconds ~/ 60} min';
    if (seconds < 86400) return 'há ${seconds ~/ 3600}h';
    return 'há ${seconds ~/ 86400}d';
  }

  String _timeLabel(dynamic value) {
    final raw = _string(value);
    if (raw.length >= 5 && RegExp(r'\d{2}:\d{2}$').hasMatch(raw)) {
      return raw.substring(raw.length - 5);
    }
    return raw;
  }

  String _conversationTimeLabel(dynamic value) {
    final date = _parseDate(value);
    if (date == null) return _timeLabel(value);

    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    }

    final today = DateTime(now.year, now.month, now.day);
    final messageDay = DateTime(date.year, date.month, date.day);
    final daysAgo = today.difference(messageDay).inDays;
    return daysAgo > 0 ? 'há ${daysAgo}d' : _timeLabel(value);
  }

  String _relativeTime(dynamic value) {
    final date = _parseDate(value);
    if (date == null) return _timeLabel(value);
    final now = DateTime.now();
    final seconds = now.difference(date).inSeconds;
    final today = DateTime(now.year, now.month, now.day);
    final messageDay = DateTime(date.year, date.month, date.day);
    final daysAgo = today.difference(messageDay).inDays;
    if (daysAgo > 0) {
      return 'há $daysAgo ${daysAgo == 1 ? 'dia' : 'dias'}';
    }
    if (seconds < 60) return 'Agora mesmo';
    if (seconds < 3600) {
      final minutes = seconds ~/ 60;
      return 'há $minutes ${minutes == 1 ? 'minuto' : 'minutos'}';
    }
    if (seconds < 86400) {
      final hours = seconds ~/ 3600;
      return 'há $hours ${hours == 1 ? 'hora' : 'horas'}';
    }
    final days = seconds ~/ 86400;
    return 'há $days ${days == 1 ? 'dia' : 'dias'}';
  }

  String _requireUserId() {
    final id = _userId;
    if (id == null || id.isEmpty || _disposed) {
      throw const PigeonApiException('A sessão Pigeon não está ativa.');
    }
    return id;
  }

  Map<String, String> get _requestHeaders {
    final cookie = _sessionCookie;
    if (cookie == null || cookie.isEmpty) return {};
    return {'Cookie': cookie};
  }

  static String _string(dynamic value) => value?.toString().trim() ?? '';

  String _firstValidPublicId(Iterable<dynamic> values) {
    for (final value in values) {
      final text = _string(value);
      if (RegExp(r'^\d{12}$').hasMatch(text)) return text;
    }
    return '';
  }

  static int _asInt(dynamic value) => int.tryParse(_string(value)) ?? 0;

  static int? _positiveInt(dynamic value) {
    final parsed = int.tryParse(_string(value));
    return parsed != null && parsed > 0 ? parsed : null;
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};
}

class PigeonApiException implements Exception {
  const PigeonApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
