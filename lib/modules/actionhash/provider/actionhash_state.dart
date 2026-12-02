import 'package:flutter/foundation.dart';

import 'actionhash_repository.dart';
import '../models/obj_ah_item.dart';

class ActionHashState extends ChangeNotifier {
  ActionHashState({required ActionHashRepository repository})
      : _repository = repository;

  final ActionHashRepository _repository;

  List<ObjAhItem> _inventoryItems = [];
  List<ObjAhItem> _storeItems = [];

  List<ObjAhItem> get items => _inventoryItems;
  List<ObjAhItem> get inventoryItems => _inventoryItems;
  List<ObjAhItem> get storeItems => _storeItems;

  bool loading = false;
  String? error;

  int _selectedTab = 0;
  String? _typeFilter;
  bool _dateMode = false;

  int get selectedTab => _selectedTab;
  String? get typeFilter => _typeFilter;
  bool get dateMode => _dateMode;

  /// Mantido como lista da tab atual para consumidores que já usam este getter.
  List<ObjAhItem> get visibleItems {
    switch (_selectedTab) {
      case 0:
        final inventory = inventoryItems;
        if (_dateMode || _typeFilter == null || _typeFilter!.isEmpty) {
          return inventory;
        }
        return inventory.where((e) => e.typeobj == _typeFilter).toList();
      case 1:
        return storeItems;
      case 2:
        return _inventoryItems
            .where(
              (e) => const {
                'obj',
                'use',
                'transation',
                'burn',
              }.contains(e.executes),
            )
            .toList();
      default:
        return items;
    }
  }

  void selectTab(int index) {
    if (index < 0 || index > 3 || index == _selectedTab) return;
    _selectedTab = index;
    notifyListeners();
  }

  void setTypeFilter(String? type) {
    if (_dateMode) return;
    if (type == _typeFilter) return;
    _typeFilter = type;
    notifyListeners();
  }

  void toggleDateMode() {
    _dateMode = !_dateMode;
    _typeFilter = null;
    notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final lists = await _repository.fetchActionHashRows();
      _inventoryItems = lists.inventory.map(ObjAhItem.fromCacheRow).toList();
      _storeItems = lists.store.map(ObjAhItem.fromCacheRow).toList();
    } catch (e) {
      error = e.toString();
      _inventoryItems = [];
      _storeItems = [];
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> executeItem(
    ObjAhItem item,
    String executes, {
    String? newOwner,
  }) async {
    await _repository.setExecutes(
      idaction: item.idaction,
      executes: executes,
      newOwner: newOwner,
    );
    await load();
  }
}