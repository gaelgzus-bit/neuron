import 'dart:convert';

class ObjAhItem {
  ObjAhItem({
    required this.idaction,
    required this.typeobj,
    required this.value,
    required this.owner,
    required this.createdAt,
    this.id = 0,
    this.updatedAt,
    this.imagePixel,
    this.planted,
    this.contentJson,
    this.limited = false,
    this.limite,
    this.transferable = true,
    this.used = false,
    this.executes = 'none',
    this.log,
  });

  final int id;
  final String idaction;
  final String typeobj;
  final String value;
  final String owner;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? imagePixel;
  final String? planted;
  final String? contentJson;
  final bool limited;
  final String? limite;
  final bool transferable;
  final bool used;
  final String executes;
  final String? log;

  Map<String, dynamic>? get _contentData {
    final source = contentJson;
    if (source == null || source.isEmpty) return null;
    try {
      final decoded = jsonDecode(source);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  /// Nome do obj.ah (content_json.name)
  String get displayName {
    final name = _contentData?['name']?.toString().trim() ?? '';
    return name.isEmpty ? 'obj.ah' : name;
  }

  String get description =>
      _contentData?['description']?.toString().trim() ?? '';

  /// Backend usa "sale": true (não for_sale)
  bool get isForSale {
    final v = _contentData?['sale'] ?? _contentData?['for_sale'];
    if (v is bool) return v;
    final s = v?.toString().toLowerCase();
    return s == 'true' || s == '1';
  }

  String get salePrice {
    final jsonPrice = _contentData?['price']?.toString().trim();
    return jsonPrice == null || jsonPrice.isEmpty ? value : jsonPrice;
  }

  factory ObjAhItem.fromCacheRow(Map<String, dynamic> r) {
    DateTime parseTs(dynamic v) {
      if (v == null) return DateTime.now();
      if (v is DateTime) return v;
      return DateTime.tryParse(v.toString()) ?? DateTime.now();
    }

    bool asBool(dynamic v, {bool fallback = false}) {
      if (v == null) return fallback;
      final s = v.toString().toLowerCase();
      if (s == 'true' || s == '1') return true;
      if (s == 'false' || s == '0') return false;
      return fallback;
    }

    String? imagePixelValue() {
      for (final key in const [
        'image_pixel',
        'imagepixel',
        'imagePixel',
        'pixel',
      ]) {
        final value = r[key]?.toString().trim();
        if (value != null &&
            value.isNotEmpty &&
            !const {'null', 'undefined', 'false', '[]', '{}', '0'}
                .contains(value.toLowerCase())) {
          return value;
        }
      }
      return null;
    }

    return ObjAhItem(
      id: r['id'] is int ? r['id'] as int : int.tryParse('${r['id']}') ?? 0,
      idaction: '${r['idaction'] ?? ''}',
      typeobj: '${r['typeobj'] ?? ''}',
      value: '${r['value'] ?? ''}',
      owner: '${r['owner'] ?? ''}',
      createdAt: parseTs(r['created_at']),
      updatedAt: r['updated_at'] != null ? parseTs(r['updated_at']) : null,
      imagePixel: imagePixelValue(),
      planted: r['planted']?.toString(),
      contentJson: r['content_json']?.toString(),
      limited: asBool(r['limited']),
      limite: r['limite']?.toString(),
      transferable: asBool(r['transferable']),
      used: asBool(r['used']),
      executes: '${r['executes'] ?? 'none'}',
      log: r['log']?.toString(),
    );
  }
}