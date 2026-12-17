import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Formato do editor: `P{paletteSize}|RRGGBB,...|indices`
/// - até 16 cores: 1 nibble por pixel (1024 hex)
/// - até 256 cores: 1 byte por pixel (2048 hex)
/// Cor de paleta `000000` → transparente (sem bloco preto).
class PixelImage extends StatefulWidget {
  const PixelImage({required this.imagePixel, super.key});

  final String? imagePixel;

  @override
  State<PixelImage> createState() => _PixelImageState();
}

class _PixelImageState extends State<PixelImage> {
  ui.Image? _image;
  bool _invalid = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant PixelImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePixel != widget.imagePixel) {
      _loadImage();
    }
  }

  void _loadImage() {
    final generation = ++_loadGeneration;
    _PixelImageData? data;
    try {
      data = _PixelImageData.parse(widget.imagePixel);
    } on FormatException catch (error) {
      debugPrint('[PixelImage] inválido: ${error.message}');
      _setEmpty(invalid: true);
      return;
    }

    if (data == null) {
      _setEmpty(invalid: false);
      return;
    }

    final rgba = Uint8List(data.indices.length * 4);
    for (var i = 0; i < data.indices.length; i++) {
      final color = data.palette[data.indices[i]] & 0xFFFFFF;
      final offset = i * 4;
      rgba[offset] = (color >> 16) & 0xFF;
      rgba[offset + 1] = (color >> 8) & 0xFF;
      rgba[offset + 2] = color & 0xFF;
      // #000000 = fundo invisível
      rgba[offset + 3] = color == 0 ? 0x00 : 0xFF;
    }

    ui.decodeImageFromPixels(
      rgba,
      32,
      32,
      ui.PixelFormat.rgba8888,
      (decoded) {
        if (!mounted || generation != _loadGeneration) {
          decoded.dispose();
          return;
        }
        final previous = _image;
        setState(() {
          _image = decoded;
          _invalid = false;
        });
        previous?.dispose();
      },
      rowBytes: 32 * 4,
    );
  }

  void _setEmpty({required bool invalid}) {
    _image?.dispose();
    _image = null;
    if (mounted) {
      setState(() => _invalid = invalid);
    } else {
      _invalid = invalid;
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_invalid) {
      return const ColoredBox(
        color: Color(0xFF704B42),
        child: Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: Colors.white70,
            size: 14,
          ),
        ),
      );
    }
    final image = _image;
    if (image == null) {
      return const ColoredBox(color: Color(0xFF62676E));
    }
    return RawImage(
      image: image,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
    );
  }
}

class _PixelImageData {
  const _PixelImageData({required this.palette, required this.indices});

  static const _pixelCount = 32 * 32;

  final List<int> palette;
  final List<int> indices;

  static _PixelImageData? parse(String? source) {
    if (source == null) return null;
    final trimmed = source.trim();
    if (trimmed.isEmpty) return null;

    final parts = trimmed.split('|');
    if (parts.length != 3) {
      throw const FormatException('expected P{n}|palette|indices');
    }

    final headerMatch = RegExp(r'^P(\d{1,3})$').firstMatch(parts[0]);
    final paletteSize = int.tryParse(headerMatch?.group(1) ?? '');
    if (paletteSize == null || paletteSize < 1 || paletteSize > 256) {
      throw const FormatException('palette size must be 1..256');
    }

    final palette = <int>[];
    for (final entry in parts[1].split(',')) {
      final cell = entry.trim();
      if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cell)) {
        throw const FormatException('palette entry must be RRGGBB');
      }
      final color = int.tryParse(cell, radix: 16);
      if (color == null) {
        throw const FormatException('invalid palette color');
      }
      palette.add(color);
    }
    if (palette.length != paletteSize) {
      throw const FormatException('palette length != P header');
    }

    final encoded = parts[2].trim();
    final usesNibble = encoded.length == _pixelCount;
    final expected = usesNibble ? _pixelCount : _pixelCount * 2;
    if (paletteSize > 16 && usesNibble) {
      throw const FormatException('>16 colors need byte indices');
    }
    if (encoded.length != expected) {
      throw const FormatException('need 1024 nibble or 2048 byte hex digits');
    }
    if (!RegExp(
      usesNibble ? r'^[0-9a-fA-F]{1024}$' : r'^[0-9a-fA-F]{2048}$',
    ).hasMatch(encoded)) {
      throw const FormatException('indices must be hex');
    }

    final indices = <int>[];
    if (usesNibble) {
      for (var i = 0; i < encoded.length; i++) {
        final index = int.parse(encoded[i], radix: 16);
        indices.add(index);
      }
    } else {
      for (var i = 0; i < encoded.length; i += 2) {
        final index = int.parse(encoded.substring(i, i + 2), radix: 16);
        indices.add(index);
      }
    }

    if (indices.length != _pixelCount ||
        indices.any((i) => i < 0 || i >= palette.length)) {
      throw const FormatException('index out of palette range');
    }

    return _PixelImageData(palette: palette, indices: indices);
  }
}
