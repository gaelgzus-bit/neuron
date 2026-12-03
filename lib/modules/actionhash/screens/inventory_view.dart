import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../media/pixel_image.dart';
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
    final piles = dateMode ? const <_Pile>[] : _pileByPlanted(filtered);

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
                : piles.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [_emptyState()],
                  )
                : GridView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1,
                        ),
                    itemCount: piles.length,
                    itemBuilder: (context, index) {
                      final pile = piles[index];
                      final sampleItem = pile.sample;
                      final resolvedName = _resolveName(sampleItem);

                      return _InventoryPixelCard(
                        item: sampleItem,
                        resolvedName: resolvedName,
                        qty: pile.qty,
                        palette: palette,
                        onExecute: onExecute,
                      );
                    },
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

  String _resolveName(ObjAhItem item) {
    final source = item.contentJson;
    if (source == null || source.isEmpty) return 'obj.ah';
    try {
      final decoded = jsonDecode(source);
      if (decoded is Map) {
        final name = decoded['name']?.toString().trim() ?? '';
        if (name.isNotEmpty) return name;
      }
    } on FormatException {
      return 'obj.ah';
    }
    return 'obj.ah';
  }

  List<_Pile> _pileByPlanted(List<ObjAhItem> list) {
    final order = <String>[];
    final buckets = <String, List<ObjAhItem>>{};

    for (final item in list) {
      final planted = item.planted?.trim() ?? '';
      final key = planted.isEmpty || planted == 'false'
          ? 'solo:${item.idaction}'
          : planted;
      buckets.putIfAbsent(key, () {
        order.add(key);
        return <ObjAhItem>[];
      }).add(item);
    }

    return [for (final key in order) _Pile(buckets[key]!)];
  }

  List<MapEntry<String, List<ObjAhItem>>> _groupByDay(List<ObjAhItem> list) {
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

class _InventoryPixelCard extends StatelessWidget {
  const _InventoryPixelCard({
    required this.item,
    required this.resolvedName,
    required this.qty,
    required this.palette,
    required this.onExecute,
  });

  final ObjAhItem item;
  final String resolvedName;
  final int qty;
  final EnxosPalette palette;
  final ObjAhExecuteCallback onExecute;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);

    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Material(
            color: const Color(0xFF111216),
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onExecute(context, item),
              child: SizedBox.expand(
                child: PixelImage(imagePixel: item.imagePixel),
              ),
            ),
          ),
          if (qty > 1)
            Positioned(
              top: 6,
              right: 6,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F766E),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: const Color(0xFF111216),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    '$qty',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pile {
  _Pile(this.items);

  final List<ObjAhItem> items;

  ObjAhItem get sample => items.first;
  int get qty => items.length;
}
