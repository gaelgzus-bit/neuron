import 'dart:convert';

import 'package:enxos/modules/pigeon/services/pigeon_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test('maps feed author id_pub and rejects invalid post ids', () async {
    final api = PigeonApi(client: _FeedResponseClient());
    addTearDown(api.dispose);
    await api.initialize('pru-test');

    final posts = await api.getFeed();

    expect(posts, hasLength(4));
    expect(posts.first.authorPubId, '935711775016');
    expect(posts.first.author.idPub, '935711775016');
    expect(posts.first.postId, 42);
    expect(posts.skip(1).map((post) => post.postId), everyElement(isNull));
  });
}

class _FeedResponseClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = request.url.host == 'tts.enxos.online'
        ? {
            'success': true,
            'chaves': [
              {'token': 'test-token'},
            ],
          }
        : {
            'status': 'success',
            'data': [
              {
                'post_id': '42',
                'id_pru_author': '1234567890',
                'id_pub_author': 'abcdefghijkl',
                'id_pub_autor': '935711775016',
                'author_name': 'Autor',
                'content': 'post válido',
                'likes_count': 0,
                'comments_count': 0,
              },
              {
                'post_id': '0',
                'id_pru_author': '1234567890',
                'id_pub_author': '935711775016',
                'author_name': 'Autor',
                'content': 'post inválido',
                'likes_count': 0,
                'comments_count': 0,
              },
              {
                'post_id': 'not-an-id',
                'id_pru_author': '1234567890',
                'id_pub_author': '935711775016',
                'author_name': 'Autor',
                'content': 'post malformado',
                'likes_count': 0,
                'comments_count': 0,
              },
              {
                'id_pru_author': '1234567890',
                'id_pub_author': '935711775016',
                'author_name': 'Autor',
                'content': 'post sem id',
                'likes_count': 0,
                'comments_count': 0,
              },
            ],
          };

    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(response))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
