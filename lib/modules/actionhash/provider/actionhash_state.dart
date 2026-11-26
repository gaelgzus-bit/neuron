import 'package:flutter/foundation.dart';

import '../mock/obj_ah_mock.dart';
import '../models/obj_ah_item.dart';

class ActionHashState extends ChangeNotifier {
  ActionHashState() : items = ObjAhMock.createItems();

  final List<ObjAhItem> items;

  int _selectedTab = 0;
  String? _typeFilter;

  int get selectedTab => _selectedTab;
  String? get typeFilter => _typeFilter;

  void selectTab(int index) {
    if (index < 0 || index > 3 || index == _selectedTab) return;
    _selectedTab = index;
    notifyListeners();
  }

  void setTypeFilter(String? type) {
    if (type == _typeFilter) return;
    _typeFilter = type;
    notifyListeners();
  }
}
