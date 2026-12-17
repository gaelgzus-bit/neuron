import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Renders the editor's `P{paletteSize}|RRGGBB,...|indices` image_pixel format.
/// Accepts either one hex nibble per pixel for palettes up to 16 colors or
/// two hexadecimal characters per pixel for byte-indexed palettes.
class PixelImage extends StatefulWidget {
  const PixelImage({required this.imagePixel, super.key});

  final String? imagePixel;

  @override
  State<PixelImage> createState() => _PixelImageState();
}

class _PixelImageState extends State<PixelImage> {
  ui.Image? _image;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant PixelImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePixel != widget.imagePixel) _loadImage();
  }

  void _loadImage() {
    final generation = ++_loadGeneration;
    final data = _PixelImageData.parse(widget.imagePixel);
    if (data == null) {
      _image?.dispose();
      _image = null;
      return;
    }

    final rgba = Uint8List(data.indices.length * 4);
    for (var i = 0; i < data.indices.length; i++) {
      final color = data.palette[data.indices[i]];
      final offset = i * 4;
      rgba[offset] = (color >> 16) & 0xFF;
      rgba[offset + 1] = (color >> 8) & 0xFF;
      rgba[offset + 2] = color & 0xFF;
      rgba[offset + 3] = 0xFF;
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
        setState(() => _image = decoded);
        previous?.dispose();
      },
      rowBytes: 32 * 4,
    );
  }

  @override
  void dispose() {
    _loadGeneration++;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
    if (source == null || source.trim().isEmpty) return null;
    final parts = source.trim().split('|');
    if (parts.length != 3) return null;

    final header = RegExp(r'^P\d{1,3}$').hasMatch(parts[0])
        ? parts[0].substring(1)
        : null;
    final paletteSize = int.tryParse(header ?? '');
    if (paletteSize == null || paletteSize < 1 || paletteSize > 256) {
      return null;
    }

    final palette = <int>[];
    for (final entry in parts[1].split(',')) {
      if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(entry)) return null;
      final color = int.tryParse(entry, radix: 16);
      if (color == null) return null;
      palette.add(color);
    }
    if (palette.length != paletteSize) return null;

    final encodedIndices = parts[2];
    final indices = <int>[];
    final usesNibbleIndices = encodedIndices.length == _pixelCount;
    final expectedLength = usesNibbleIndices
        ? _pixelCount
        : _pixelCount * 2;
    if ((paletteSize > 16 && usesNibbleIndices) ||
        encodedIndices.length != expectedLength ||
        !RegExp(
          usesNibbleIndices
              ? r'^[0-9a-fA-F]{1024}$'
              : r'^[0-9a-fA-F]{2048}$',
        ).hasMatch(encodedIndices)) {
      return null;
    }
    if (usesNibbleIndices) {
      for (final digit in encodedIndices.split('')) {
        final index = int.tryParse(digit, radix: 16);
        if (index == null) return null;
        indices.add(index);
      }
    } else {
      for (var offset = 0; offset < encodedIndices.length; offset += 2) {
        final index = int.tryParse(
          encodedIndices.substring(offset, offset + 2),
          radix: 16,
        );
        if (index == null) return null;
        indices.add(index);
      }
    }

    if (indices.length != _pixelCount ||
        indices.any((index) => index < 0 || index >= palette.length)) {
      return null;
    }
    return _PixelImageData(palette: palette, indices: indices);
  }
}
