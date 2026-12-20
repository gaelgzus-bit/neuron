import 'dart:convert';

import 'package:enxos/modules/pigeon/models/pigeon_models.dart';
import 'package:enxos/modules/pigeon/services/pigeon_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

String mysqlDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year} '
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

void main() {
  test('shows time today and relative day for older inbox messages', () async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final client = _PigeonApiClient({
      'get_inbox': {
        'status': 'success',
        'data': [
          {
            'id_mail': '2',
            'id_pru_from': 'contact-today',
            'id_pru_to': 'me',
            'content': 'Hoje',
            'created_at': mysqlDate(now),
          },
          {
            'id_mail': '1',
            'id_pru_from': 'contact-yesterday',
            'id_pru_to': 'me',
            'content': 'Ontem',
            'created_at': mysqlDate(yesterday),
          },
        ],
      },
    });
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('me');

    final conversations = await api.getInbox();

    expect(conversations.map((item) => item.timeLabel), [
      '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}',
      'há 1d',
    ]);
    expect(client.lastPath, '/src/orp0141.php');
  });

  test('uses the Pigeon status endpoint for contact profile details', () async {
    final api = PigeonApi(
      client: _PigeonApiClient({
        'get_profile_full': {
          'status': 'success',
          'profile': {'prof_bio': 'Bio', 'prof_photo': '', 'prof_verified': 0},
        },
        'get_status': {'status': 'success', 'label': 'há 30d'},
      }),
    );
    addTearDown(api.dispose);
    await api.initialize('me');

    final profile = await api.getContactProfile(
      const PigeonProfile(id: 'contact', name: 'Contato'),
    );

    expect(profile.isOnline, isFalse);
    expect(profile.lastSeen, 'há 30d');
  });

  test('uses public name and badge data in contact profile details', () async {
    final api = PigeonApi(
      client: _PigeonApiClient({
        'get_profile_full': {
          'status': 'success',
          'custom_name': 'contact',
          'profile': {
            'name': 'Nome público',
            'prof_bio': 'Bio pública',
            'prof_photo': '/assets/global/avatar.png',
            'prof_verified': 0,
            'show_badges': 1,
            'badges': [
              {'image_pixel': 'P1|000000|'.padRight(1033, '0'), 'description': 'Badge'},
            ],
          },
        },
        'get_status': {'status': 'success', 'label': 'há 2d'},
      }),
    );
    addTearDown(api.dispose);
    await api.initialize('me');

    final profile = await api.getContactProfile(
      const PigeonProfile(id: 'contact', name: 'contact'),
    );

    expect(profile.name, 'Nome público');
    expect(profile.bio, 'Bio pública');
    expect(profile.avatarUrl, 'https://pigeon.enxos.online/assets/global/avatar.png');
    expect(profile.lastSeen, 'há 2d');
    expect(profile.showBadges, isTrue);
    expect(profile.badges.single.description, 'Badge');
  });

  test('shows relative timestamps inside chat bubbles', () async {
    final now = DateTime.now();
    final sentAt = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).subtract(const Duration(minutes: 3));
    final api = PigeonApi(
      client: _PigeonApiClient({
        'get_messages': {
          'status': 'success',
          'data': [
            {
              'id_mail': '9',
              'id_pru_from': 'contact',
              'id_pru_to': 'me',
              'content': 'Mensagem antiga',
              'created_at': mysqlDate(sentAt),
            },
          ],
        },
      }),
    );
    addTearDown(api.dispose);
    await api.initialize('me');

    final messages = await api.getMessages('contact');

    expect(messages.single.timeLabel, 'há 3 minutos');
  });

  test('parses image and PTT message types and media URLs', () async {
    final api = PigeonApi(
      client: _PigeonApiClient({
        'get_messages': {
          'status': 'success',
          'data': [
            {
              'id_mail': '10',
              'id_pru_from': 'me',
              'id_pru_to': 'contact',
              'content': '',
              'type_mail': 'image',
              'media_url': '/assets/global/chat_image.png',
              'created_at': DateTime.now().toIso8601String(),
            },
            {
              'id_mail': '11',
              'id_pru_from': 'contact',
              'id_pru_to': 'me',
              'content': '',
              'type_mail': 'ptt',
              'media_url': '/assets/sounds/talkie/chat_audio.m4a',
              'created_at': DateTime.now().toIso8601String(),
            },
          ],
        },
      }),
    );
    addTearDown(api.dispose);
    await api.initialize('me');

    final messages = await api.getMessages('contact');

    expect(messages.map((message) => message.type), [
      PigeonMessageType.image,
      PigeonMessageType.ptt,
    ]);
    expect(
      messages.first.mediaUrl,
      'https://pigeon.enxos.online/assets/global/chat_image.png',
    );
    expect(
      messages.last.mediaUrl,
      'https://pigeon.enxos.online/assets/sounds/talkie/chat_audio.m4a',
    );
  });

  test('loads queued group PTTs through the existing dispatcher route', () async {
    final client = _PigeonApiClient({
      'next_group_ptt': {
        'status': 'success',
        'data': {
          'id': 42,
          'group_id': 7,
          'id_pru_from': 'contact',
          'sender_name': 'Contato',
          'file_url': '/assets/sounds/talkie/group_ptt.m4a',
          'created_at': DateTime.now().toIso8601String(),
        },
      },
    });
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('me');

    final beep = await api.getNextGroupPtt(7);

    expect(beep?.id, 42);
    expect(beep?.groupId, 7);
    expect(beep?.senderName, 'Contato');
    expect(client.lastPath, '/src/orp0141.php');
  });

  test('publishes the selected badge cover and visibility preference', () async {
    final client = _PigeonApiClient({
      'update_profile': {'status': 'success'},
      'get_profile': {
        'status': 'success',
        'data': {
          'name': 'Nome público',
          'show_badges': 0,
          'badges': [],
        },
      },
    });
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('me');

    final profile = await api.updateProfile(
      bio: 'Bio',
      badges: const [
        PigeonProfileBadge(imagePixel: 'pixel-data', description: 'Emblema'),
      ],
      showBadges: false,
    );

    expect(client.lastProfileUpdate, {
      'bio': 'Bio',
      'photo': null,
      'show_badges': false,
      'badges': [
        {'image_pixel': 'pixel-data', 'description': 'Emblema'},
      ],
    });
    expect(profile.showBadges, isFalse);
  });

  test('uses the server feed scope and reads the public profile name', () async {
    final client = _PigeonApiClient({
      'get_feed': {
        'status': 'success',
        'scope': 'global',
        'feed_scope': 'global',
        'owner_name': 'Nome público',
        'data': [
          {
            'post_id': '1',
            'id_pru_author': 'author-id',
            'author_name': 'Nome real do autor',
            'content': 'Post global',
          },
        ],
      },
      'get_profile': {
        'status': 'success',
        'data': {
          'name': 'Nome público',
          'prof_bio': '',
          'prof_photo': '',
          'prof_verified': 0,
        },
      },
    });
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('me');

    final posts = await api.getFeed();
    final profile = await api.getOwnProfile();

    expect(api.feedScope, PigeonFeedScope.global);
    expect(client.lastFeedRequestScope, isNull);
    expect(posts.single.author.name, 'Nome real do autor');
    expect(profile.name, 'Nome público');
  });

  test('saves feed scope and reloads without a scope query parameter', () async {
    final client = _PigeonApiClient({
      'set_feed_scope': {
        'status': 'success',
        'feed_scope': 'global',
      },
      'get_feed': {
        'status': 'success',
        'scope': 'global',
        'feed_scope': 'global',
        'data': [],
      },
    });
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('me');

    await api.setFeedScope(PigeonFeedScope.global);
    await api.getFeed();

    expect(client.lastFeedScopeUpdate, {'scope': 'global'});
    expect(client.lastFeedRequestScope, isNull);
    expect(api.feedScope, PigeonFeedScope.global);
  });

  test('sends an optional image with a feed post', () async {
    final client = _PigeonApiClient({
      'create_post': {'status': 'success'},
    });
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('me');

    await api.createPost(
      '',
      imageDataUri: 'data:image/png;base64,aGVsbG8=',
    );

    expect(client.lastPostBody, {
      'content': '',
      'image': 'data:image/png;base64,aGVsbG8=',
    });
  });
}

class _PigeonApiClient extends http.BaseClient {
  _PigeonApiClient(this.responses);

  final Map<String, Map<String, dynamic>> responses;
  Map<String, dynamic>? lastPostBody;
  Map<String, dynamic>? lastProfileUpdate;
  String? lastFeedRequestScope;
  String? lastPath;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final action = request.url.queryParameters['action'];
    lastPath = request.url.path;
    if (action == 'get_feed') {
      lastFeedRequestScope = request.url.queryParameters['scope'];
    }
    if (action == 'create_post' && request is http.Request) {
      lastPostBody = jsonDecode(request.body) as Map<String, dynamic>;
    }
    if ((action == 'update_profile' || action == 'set_feed_scope') &&
        request is http.Request) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (action == 'update_profile') {
        lastProfileUpdate = body;
      } else {
        lastFeedScopeUpdate = body;
      }
    }

    final response = request.url.host == 'tts.enxos.online'
        ? {
            'success': true,
            'chaves': [
              {'token': 'test-token'},
            ],
          }
        : responses[action] ?? {'status': 'success', 'data': []};
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(response))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Map<String, dynamic>? lastFeedScopeUpdate;
}
