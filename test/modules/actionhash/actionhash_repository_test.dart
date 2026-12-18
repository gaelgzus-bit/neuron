import 'package:enxos/modules/actionhash/provider/actionhash_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rejects a missing idaction before sending a request', () async {
    final repository = CacheActionHashRepository(cookie: () => 'session');

    await expectLater(
      repository.setExecutes(
        idaction: '   ',
        executes: 'transation',
        newOwner: '123456789012',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('requires a valid post id for gift transfers', () async {
    final repository = CacheActionHashRepository(cookie: () => 'session');

    await expectLater(
      repository.setExecutes(
        idaction: 'action-1',
        executes: 'transation',
        newOwner: '123456789012',
        asGift: true,
      ),
      throwsA(isA<StateError>()),
    );
  });
}
