import 'package:flutter/foundation.dart';

import 'enx_module.dart';
import 'enx_route.dart';

typedef EnxModuleUnlockCheck = bool Function(EnxModule module);
typedef EnxModuleOpen = void Function(EnxModule module);
typedef EnxModuleUnlockRequest = Future<bool> Function(EnxModule module);

class EnxRouter extends ChangeNotifier {
  EnxRouter({
    required EnxModuleUnlockCheck isUnlocked,
    required EnxModuleOpen openModule,
    required EnxModuleUnlockRequest requestUnlock,
  }) : _isUnlocked = isUnlocked,
       _openModule = openModule,
       _requestUnlock = requestUnlock;

  final EnxModuleUnlockCheck _isUnlocked;
  final EnxModuleOpen _openModule;
  final EnxModuleUnlockRequest _requestUnlock;

  EnxRoute? _active;
  EnxRoute? _pending;

  EnxRoute? get active => _active;
  EnxRoute? get pending => _pending;

  static bool requiresFreshPin(EnxModule module, String? action) {
    final normalizedAction = action?.trim().toLowerCase();
    return module == EnxModule.inasx &&
        (normalizedAction == 'pay' || normalizedAction == 'checkout');
  }

  Future<void> open(EnxRoute route) async {
    final needsFreshPin = requiresFreshPin(route.module, route.action);
    if (_isUnlocked(route.module) && !needsFreshPin) {
      _pending = null;
      _activate(route);
      return;
    }

    _pending = route;
    notifyListeners();

    late final bool unlocked;
    try {
      unlocked = await _requestUnlock(route.module);
    } catch (_) {
      if (identical(_pending, route)) {
        _pending = null;
        notifyListeners();
      }
      rethrow;
    }

    if (!unlocked) {
      if (identical(_pending, route)) {
        _pending = null;
        notifyListeners();
      }
      return;
    }

    // The unlock dialog may already have resumed this route after the PIN
    // succeeded. In that case _pending is no longer this route.
    if (identical(_pending, route)) {
      resumeAfterUnlock(route.module);
    }
  }

  void resumeAfterUnlock(EnxModule module) {
    final route = _pending;
    if (route == null || route.module != module) return;

    _pending = null;
    _activate(route);
  }

  void clearActive() {
    if (_active == null) return;
    _active = null;
    notifyListeners();
  }

  void _activate(EnxRoute route) {
    _active = route;
    notifyListeners();
    _openModule(route.module);
  }
}
