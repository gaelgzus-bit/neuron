import '../models/obj_ah_item.dart';

class StoreCatalogMock {
  const StoreCatalogMock._();

  static List<ObjAhItem> createItems() => [
    ObjAhItem(
      idaction: 'AH-S101',
      typeobj: 'coin',
      value: '85',
      owner: 'seller-aurora',
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      planted: 'series-aurora-01',
      contentJson: '{"for_sale": true, "price": "85"}',
      imagePixel: _pixelArt(0),
    ),
    ObjAhItem(
      idaction: 'AH-S102',
      typeobj: 'badge',
      value: '120',
      owner: 'seller-nova',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      planted: 'series-nova-04',
      contentJson: '{"for_sale": true, "price": "120"}',
      imagePixel: _pixelArt(1),
    ),
    ObjAhItem(
      idaction: 'AH-S103',
      typeobj: 'pop',
      value: '45',
      owner: 'seller-orbit',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      planted: 'series-orbit-02',
      contentJson: '{"for_sale": true, "price": ""}',
      imagePixel: _pixelArt(2),
    ),
  ];

  static String _pixelArt(int motif) {
    const colors = '101820,005B66,08C6D4,F2C14E,F5F2E8';
    const paletteIndices = '01234';
    final indices = StringBuffer();

    for (var y = 0; y < 32; y++) {
      for (var x = 0; x < 32; x++) {
        final dx = (x - 15).abs();
        final dy = (y - 15).abs();
        final distance = dx * dx + dy * dy;
        final diamondDistance = dx + dy;
        final pixel = switch (motif) {
          0 => distance > 196
              ? 0
              : distance > 144
              ? 3
              : (x + y) % 6 < 2
              ? 2
              : 1,
          1 => diamondDistance > 15
              ? 0
              : diamondDistance > 10
              ? 4
              : (x + y) % 4 < 2
              ? 3
              : 2,
          _ => x < 4 || x > 27 || y < 4 || y > 27
              ? 0
              : x < 7 || x > 24 || y < 7 || y > 24
              ? 1
              : (x ~/ 4 + y ~/ 4) % 2 == 0
              ? 2
              : 4,
        };
        indices.write(paletteIndices[pixel]);
      }
    }

    return 'P5|$colors|${indices.toString()}';
  }
}
