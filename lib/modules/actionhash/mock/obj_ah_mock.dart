import '../models/obj_ah_item.dart';

class ObjAhMock {
  const ObjAhMock._();

  static List<ObjAhItem> createItems() => [
    ObjAhItem(
      idaction: 'AH001',
      typeobj: 'coin',
      value: '100',
      owner: '935711775016',
      createdAt: DateTime.now(),
    ),
    ObjAhItem(
      idaction: 'AH002',
      typeobj: 'badge',
      value: '1',
      owner: '935711775016',
      createdAt: DateTime.now(),
    ),
    ObjAhItem(
      idaction: 'AH003',
      typeobj: 'text',
      value: '',
      owner: '935711775016',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    ObjAhItem(
      idaction: 'AH004',
      typeobj: 'pop',
      value: '50',
      owner: '935711775016',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    ObjAhItem(
      idaction: 'AH005',
      typeobj: 'coin',
      value: '25',
      owner: '935711775016',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];
}
