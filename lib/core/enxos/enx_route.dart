import 'enx_module.dart';

class EnxRoute {
  const EnxRoute({
    required this.module,
    this.action,
    this.params = const {},
  });

  static const Object _unset = Object();

  final EnxModule module;
  final String? action;
  final Map<String, String> params;

  String? get idaction => params['idaction'];
  String? get price => params['price'];
  String? get returnRef => params['return_ref'];

  EnxModule? get returnModule {
    final value = params['return']?.trim().toLowerCase();
    if (value == null || value.isEmpty) return null;

    for (final candidate in EnxModule.values) {
      if (candidate.name.toLowerCase() == value ||
          candidate.title.toLowerCase() == value ||
          candidate.abbreviation.toLowerCase() == value ||
          candidate.id.toLowerCase() == value) {
        return candidate;
      }
    }
    return null;
  }

  EnxRoute copyWith({
    EnxModule? module,
    Object? action = _unset,
    Map<String, String>? params,
  }) {
    return EnxRoute(
      module: module ?? this.module,
      action: identical(action, _unset) ? this.action : action as String?,
      params: params ?? this.params,
    );
  }
}
