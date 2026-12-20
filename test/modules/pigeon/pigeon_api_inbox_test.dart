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
    final api = PigeonApi(
      client: _PigeonApiClient({
        'get_mails': {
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
      }),
    );
    addTearDown(api.dispose);
    await api.initialize('me');

    final conversations = await api.getInbox();

    expect(conversations.map((item) => item.timeLabel), [
      '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}',
      'há 1d',
    ]);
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
        'get_mails': {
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

  test('requests the global feed and reads the public profile name', () async {
    final client = _PigeonApiClient({
      'get_feed': {
        'status': 'success',
        'owner_name': 'Nome público',
        'data': [],
      },
      'get_profile': {
        'status': 'success',
        'data': {'prof_bio': '', 'prof_photo': '', 'prof_verified': 0},
      },
    });
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('me');

    await api.getFeed(global: true);
    final profile = await api.getOwnProfile();

    expect(client.lastFeedScope, 'global');
    expect(profile.name, 'Nome público');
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
  String? lastFeedScope;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final action = request.url.queryParameters['action'];
    if (action == 'get_feed') {
      lastFeedScope = request.url.queryParameters['scope'];
    }
    if (action == 'create_post' && request is http.Request) {
      lastPostBody = jsonDecode(request.body) as Map<String, dynamic>;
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
}
