import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

class PigeonPickedImage {
  const PigeonPickedImage({required this.bytes, required this.dataUri});

  final Uint8List bytes;
  final String dataUri;
}

Future<PigeonPickedImage?> pickPigeonImage() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    imageQuality: 85,
  );
  if (file == null) return null;

  final bytes = await file.readAsBytes();
  if (bytes.length > 5 * 1024 * 1024) {
    throw const PigeonImageException('A imagem deve ter no máximo 5 MB.');
  }

  final mimeType = _imageMimeType(file);
  if (mimeType == null) {
    throw const PigeonImageException('Use uma imagem JPEG, PNG ou WebP.');
  }
  return PigeonPickedImage(
    bytes: bytes,
    dataUri: 'data:$mimeType;base64,${base64Encode(bytes)}',
  );
}

String? _imageMimeType(XFile file) {
  final mimeType = file.mimeType?.toLowerCase();
  if (const {'image/jpeg', 'image/png', 'image/webp'}.contains(mimeType)) {
    return mimeType;
  }

  final extension = file.name.split('.').last.toLowerCase();
  return switch (extension) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => null,
  };
}

class PigeonImageException implements Exception {
  const PigeonImageException(this.message);

  final String message;

  @override
  String toString() => message;
}
