import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/obj_ah_item.dart';
import '../widgets/day_section.dart';
import '../widgets/obj_tile.dart';
import '../widgets/type_chips.dart';

class InventoryView extends StatelessWidget {
  const InventoryView({
    required this.items,
    required this.typeFilter,
    required this.onTypeFilter,
    required this.dateMode,
    required this.onToggleDate,
    required this.palette,
    required this.onExecute,
    this.onRefresh,
    super.key,
  });

  final List<ObjAhItem> items;
  final String? typeFilter;
  final ValueChanged<String?> onTypeFilter;
  final bool dateMode;
  final VoidCallback onToggleDate;
  final EnxosPalette palette;
  final ObjAhExecuteCallback onExecute;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final filtered = dateMode || typeFilter == null
        ? items
        : items.where((item) => item.typeobj == typeFilter).toList();
    final sections = dateMode ? _groupByDay(filtered) : const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TypeChips(
          selectedType: typeFilter,
          onSelected: onTypeFilter,
          dateMode: dateMode,
          onToggleDate: onToggleDate,
          palette: palette,
        ),
        Expanded(
          child: _refreshable(
            dateMode
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                    children: filtered.isEmpty
                        ? [_emptyState()]
                        : sections
                              .map(
                                (section) => DaySection(
                                  label: section.key,
                                  items: section.value,
                                  palette: palette,
                                  onExecute: onExecute,
                                ),
                              )
                              .toList(),
                  )
                : filtered.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [_emptyState()],
                  )
                : GridView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                          childAspectRatio: 1,
                        ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) =>
                        ObjTile(
                          item: filtered[index],
                          palette: palette,
                          onExecute: onExecute,
                        ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _refreshable(Widget child) {
    final refresh = onRefresh;
    return refresh == null
        ? child
        : RefreshIndicator(onRefresh: refresh, child: child);
  }

  Widget _emptyState() => SizedBox(
    height: 220,
    child: Center(
      child: Text(
        'Nenhum obj.ah neste filtro',
        style: TextStyle(color: palette.textMuted),
      ),
    ),
  );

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
