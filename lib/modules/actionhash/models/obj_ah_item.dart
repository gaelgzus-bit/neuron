import 'dart:convert';

class ObjAhItem {
  ObjAhItem({
    required this.id,
    required this.idaction,
    required this.typeobj,
    required this.value,
    required this.owner,
    required this.createdAt,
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
  final String executes; // obj | none | use | transation | burn
  final String? log;

  bool get isForSale {
    final sale = _contentData?['sale'];
    final normalized = sale?.toString().trim().toLowerCase();
    return sale == true || sale == 1 || normalized == 'true' || normalized == '1';
  }

  String get salePrice {
    final jsonPrice = _contentData?['price'];
    return jsonPrice == null ? value : jsonPrice.toString();
  }

  bool get isPending =>
      executes == 'obj' ||
      executes == 'use' ||
      executes == 'transation' ||
      executes == 'burn';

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

    return ObjAhItem(
      id: r['id'] is int ? r['id'] as int : int.tryParse('${r['id']}') ?? 0,
      idaction: '${r['idaction'] ?? ''}',
      typeobj: '${r['typeobj'] ?? ''}',
      value: '${r['value'] ?? ''}',
      owner: '${r['owner'] ?? ''}',
      createdAt: parseTs(r['created_at']),
      updatedAt: r['updated_at'] != null ? parseTs(r['updated_at']) : null,
      imagePixel: r['image_pixel']?.toString(),
      planted: r['planted']?.toString(),
      contentJson: r['content_json']?.toString(),
      limited: asBool(r['limited']),
      limite: r['limite']?.toString(),
      transferable: asBool(r['transferable'], fallback: true),
      used: asBool(r['used']),
      executes: '${r['executes'] ?? 'none'}',
      log: r['log']?.toString(),
    );
  }
}