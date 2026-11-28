class ObjAhItem {
  ObjAhItem({
    required this.idaction,
    required this.typeobj,
    required this.value,
    required this.owner,
    required this.createdAt,
    this.imagePixel,
  });

  final String idaction;
  final String typeobj;
  final String value;
  final String owner;
  final DateTime createdAt;
  final String? imagePixel;
}
