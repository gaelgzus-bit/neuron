import 'dart:convert';

class ObjAhItem {
  ObjAhItem({
    required this.idaction,
    required this.typeobj,
    required this.value,
    required this.owner,
    required this.createdAt,
    this.imagePixel,
    this.planted,
    this.contentJson,
  });

  final String idaction;
  final String typeobj;
  final String value;
  final String owner;
  final DateTime createdAt;
  final String? imagePixel;
  final String? planted;
  final String? contentJson;

  bool get isForSale => _contentData?['for_sale'] == true;

  String get salePrice {
    final jsonPrice = _contentData?['price']?.toString().trim();
    return jsonPrice == null || jsonPrice.isEmpty ? value : jsonPrice;
  }

  Map<String, dynamic>? get _contentData {
    final source = contentJson;
    if (source == null || source.isEmpty) return null;
    try {
      final decoded = jsonDecode(source);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}
