import 'dart:convert';

import 'package:enxos/modules/pigeon/services/pigeon_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test('uses the Pigeon ID and public ID separately for feed requests', () async {
    final client = _PigeonApiClient();
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);

    await api.initialize('module-id-10', publicId: 'public-id-12');
    await api.getFeed();

    expect(client.tokenRequest?.queryParameters['id_pub'], 'public-id-12');
    expect(client.feedRequest?.queryParameters['id_pru'], 'module-id-10');
    expect(client.feedRequest?.queryParameters['id_pub'], 'public-id-12');
  });

  test('does not interpret a malformed feed response as an empty feed', () async {
    final client = _PigeonApiClient(feedResponse: {'status': 'success'});
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('module-id-10', publicId: 'public-id-12');

    await expectLater(api.getFeed(), throwsA(isA<PigeonApiException>()));
  });

  test(
    'deduplicates profile badges by image pixel without case differences',
    () async {
      final client = _PigeonApiClient(
        profileResponse: {
          'status': 'success',
          'data': {
            'name': 'Test user',
            'badges': [
              {'image_pixel': 'P1|ABCDEF|00', 'description': 'First'},
              {'image_pixel': 'p1|abcdef|00', 'description': 'Duplicate'},
              {'image_pixel': 'P1|123456|00', 'description': 'Second'},
            ],
          },
        },
      );
      final api = PigeonApi(client: client);
      addTearDown(api.dispose);
      await api.initialize('module-id-10', publicId: 'public-id-12');

      final profile = await api.getOwnProfile();

      expect(
        profile.badges.map((badge) => badge.imagePixel).toList(),
        ['P1|ABCDEF|00', 'P1|123456|00'],
      );
    },
  );

  test('shows a JSON error message returned with an HTTP failure', () async {
    final client = _PigeonApiClient(
      profileResponse: {
        'status': 'error',
        'message': 'Falha interna no Pigeon.',
        'diagnostic': {
          'action': 'get_profile',
          'stage': 'get_profile:badge_schema',
          'type': 'PDOException',
          'sqlstate': '42S02',
        },
      },
      profileStatusCode: 500,
    );
    final api = PigeonApi(client: client);
    addTearDown(api.dispose);
    await api.initialize('module-id-10', publicId: 'public-id-12');

    await expectLater(
      api.getOwnProfile(),
      throwsA(
        isA<PigeonApiException>().having(
          (error) => error.message,
          'message',
          allOf(
            contains('Falha interna no Pigeon.'),
            contains('stage=get_profile:badge_schema'),
            contains('sqlstate=42S02'),
          ),
        ),
      ),
    );
  });
}

class _PigeonApiClient extends http.BaseClient {
  _PigeonApiClient({
    this.feedResponse,
    this.profileResponse,
    this.profileStatusCode = 200,
  });

  final Map<String, dynamic>? feedResponse;
  final Map<String, dynamic>? profileResponse;
  final int profileStatusCode;
  Uri? tokenRequest;
  Uri? feedRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final uri = request.url;
    Map<String, dynamic> body;
    var statusCode = 200;
    if (uri.host == 'tts.enxos.online') {
      tokenRequest = uri;
      body = {
        'success': true,
        'chaves': [
          {'token': 'test-token'},
        ],
      };
    } else if (uri.queryParameters['action'] == 'get_profile') {
      body = profileResponse ?? {'status': 'success', 'data': {}};
      statusCode = profileStatusCode;
    } else {
      feedRequest = uri;
      body = feedResponse ?? {'status': 'success', 'data': []};
    }

    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
