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
}

class _PigeonApiClient extends http.BaseClient {
  _PigeonApiClient({this.feedResponse});

  final Map<String, dynamic>? feedResponse;
  Uri? tokenRequest;
  Uri? feedRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final uri = request.url;
    Map<String, dynamic> body;
    if (uri.host == 'tts.enxos.online') {
      tokenRequest = uri;
      body = {
        'success': true,
        'chaves': [
          {'token': 'test-token'},
        ],
      };
    } else {
      feedRequest = uri;
      body = feedResponse ?? {'status': 'success', 'data': []};
    }

    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
