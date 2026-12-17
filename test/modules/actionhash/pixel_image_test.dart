import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:enxos/modules/actionhash/media/pixel_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders 1024 nibble indices for a P8 palette', (tester) async {
    const palette = [
      '000000',
      'ffffff',
      '080808',
      '00ffff',
      'c8a808',
      '7a6400',
      '332700',
      'ff00ff',
    ];
    final indices = List.generate(
      32 * 32,
      (index) => index.isEven ? '0' : '1',
    ).join();

    final bytes = await _render(
      tester,
      'P8|${palette.join(',')}|$indices',
    );

    expect(_rgbaAt(bytes, 0), [0, 0, 0, 255]);
    expect(_rgbaAt(bytes, 1), [255, 255, 255, 255]);
  });

  testWidgets('accepts nibble indices for a P16 palette', (tester) async {
    final palette = List.generate(
      16,
      (index) => index == 15
          ? '00ff00'
          : index.toRadixString(16).padLeft(6, '0'),
    );
    final indices = List.filled(32 * 32, 'f').join();

    final bytes = await _render(
      tester,
      'P16|${palette.join(',')}|$indices',
    );

    expect(_rgbaAt(bytes, 0), [0, 255, 0, 255]);
  });

  testWidgets('renders 2048 byte-index digits for a P8 palette', (
    tester,
  ) async {
    const palette = [
      '000000',
      'ffffff',
      '080808',
      '00ffff',
      'c8a808',
      '7a6400',
      '332700',
      'ff00ff',
    ];
    final indices = List.generate(
      32 * 32,
      (index) => index.isEven ? '00' : '01',
    ).join();

    final bytes = await _render(
      tester,
      'P8|${palette.join(',')}|$indices',
    );

    expect(_rgbaAt(bytes, 0), [0, 0, 0, 255]);
    expect(_rgbaAt(bytes, 1), [255, 255, 255, 255]);
  });

  testWidgets('renders byte indices up to 255 for a P256 palette', (
    tester,
  ) async {
    final palette = List.generate(
      256,
      (index) => index == 255
          ? 'ff0000'
          : index.toRadixString(16).padLeft(6, '0'),
    );
    final indices = List.filled(32 * 32, 'ff').join();

    final bytes = await _render(
      tester,
      'P256|${palette.join(',')}|$indices',
    );

    expect(_rgbaAt(bytes, 0), [255, 0, 0, 255]);
  });

  testWidgets('rejects nibble indices for a palette larger than 16', (
    tester,
  ) async {
    final palette = List.generate(
      17,
      (index) => index.toRadixString(16).padLeft(6, '0'),
    );
    final indices = List.filled(32 * 32, '0').join();

    await tester.pumpWidget(
      MaterialApp(
        home: PixelImage(imagePixel: 'P17|${palette.join(',')}|$indices'),
      ),
    );

    expect(find.byTooltip('Imagepixel inválido'), findsOneWidget);
  });

  testWidgets('distinguishes malformed imagepixels from missing pixels', (
    tester,
  ) async {
    const palette = [
      '000000',
      'ffffff',
      '080808',
      '00ffff',
      'c8a808',
      '7a6400',
      '332700',
      'ff00ff',
    ];
    final malformedPixels = [
      'P8|000000|${List.filled(32 * 32, '0').join()}',
      'P8|${palette.join(',')}|0',
      'P8|${palette.join(',')}|${List.filled(32 * 32, '8').join()}',
    ];
    for (final imagePixel in malformedPixels) {
      await tester.pumpWidget(
        MaterialApp(home: PixelImage(imagePixel: imagePixel)),
      );
      expect(find.byTooltip('Imagepixel inválido'), findsOneWidget);
    }

    await tester.pumpWidget(
      const MaterialApp(home: PixelImage(imagePixel: null)),
    );

    expect(find.byTooltip('Imagepixel inválido'), findsNothing);
  });
}

Future<ByteData> _render(WidgetTester tester, String imagePixel) async {
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox(
        width: 32,
        height: 32,
        child: PixelImage(imagePixel: imagePixel),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final rawImage = tester.widget<RawImage>(find.byType(RawImage));
  final image = rawImage.image;
  expect(image, isNotNull);
  final bytes = await image!.toByteData(format: ui.ImageByteFormat.rawRgba);
  expect(bytes, isNotNull);
  return bytes!;
}

List<int> _rgbaAt(ByteData bytes, int pixelIndex) {
  final offset = pixelIndex * 4;
  return List.generate(4, (channel) => bytes.getUint8(offset + channel));
}
