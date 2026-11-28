import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/obj_ah_item.dart';
import '../widgets/day_section.dart';
import '../widgets/type_chips.dart';

class InventoryView extends StatelessWidget {
  const InventoryView({
    required this.items,
    required this.typeFilter,
    required this.onTypeFilter,
    required this.palette,
    super.key,
  });

  final List<ObjAhItem> items;
  final String? typeFilter;
  final ValueChanged<String?> onTypeFilter;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    final filtered = typeFilter == null
        ? items
        : items.where((item) => item.typeobj == typeFilter).toList();
    final sections = _groupByDay(filtered);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TypeChips(
          selectedType: typeFilter,
          onSelected: onTypeFilter,
          palette: palette,
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Nenhum obj.ah neste filtro',
                    style: TextStyle(color: palette.textMuted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                  itemCount: sections.length,
                  itemBuilder: (context, index) {
                    final section = sections[index];
                    return DaySection(
                      label: section.key,
                      items: section.value,
                      palette: palette,
                    );
                  },
                ),
        ),
      ],
    );
  }

  List<MapEntry<String, List<ObjAhItem>>> _groupByDay(
    List<ObjAhItem> list,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final map = <String, List<ObjAhItem>>{};
    for (final item in list) {
      final date = DateTime(
        item.createdAt.year,
        item.createdAt.month,
        item.createdAt.day,
      );
      final label = date == today
          ? 'Today'
          : date == yesterday
          ? 'Yesterday'
          : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
      map.putIfAbsent(label, () => []).add(item);
    }

    // Ordem: Today, Yesterday, depois datas mais recentes.
    final order = <String>[];
    if (map.containsKey('Today')) order.add('Today');
    if (map.containsKey('Yesterday')) order.add('Yesterday');
    final rest = map.keys
        .where((label) => label != 'Today' && label != 'Yesterday')
        .toList()
      ..sort((a, b) => b.compareTo(a));
    order.addAll(rest);

    return order.map((label) => MapEntry(label, map[label]!)).toList();
  }
}
