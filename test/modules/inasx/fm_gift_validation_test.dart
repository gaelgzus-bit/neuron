import 'package:enxos/modules/inasx/provider/inasx_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rejects a zero post id before creating a gift order', () async {
    final repository = CacheInasxRepository(cookie: () => 'session');

    await expectLater(
      repository.createFmOrder(
        fmExt: 'fm-123456',
        inasxExt: 'mt-123456',
        idaction: 'action-1',
        value: '10',
        buyer: '111111111111',
        seller: '222222222222',
        deliverTo: '333333333333',
        giftPost: '0',
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message.toString(),
          'message',
          contains('id_post'),
        ),
      ),
    );
  });

  test('rejects an invalid gift recipient before creating an order', () async {
    final repository = CacheInasxRepository(cookie: () => 'session');

    await expectLater(
      repository.createFmOrder(
        fmExt: 'fm-123456',
        inasxExt: 'mt-123456',
        idaction: 'action-1',
        value: '10',
        buyer: '111111111111',
        seller: '222222222222',
        deliverTo: '1234567890',
        giftPost: '42',
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message.toString(),
          'message',
          contains('id_pub'),
        ),
      ),
    );
  });

  test(
    'rejects a recipient without a post id before creating an order',
    () async {
      final repository = CacheInasxRepository(cookie: () => 'session');

      await expectLater(
        repository.createFmOrder(
          fmExt: 'fm-123456',
          inasxExt: 'mt-123456',
          idaction: 'action-1',
          value: '10',
          buyer: '111111111111',
          seller: '222222222222',
          deliverTo: '333333333333',
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message.toString(),
            'message',
            contains('id_post'),
          ),
        ),
      );
    },
  );
}
