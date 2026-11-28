import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';

class FloatingTray extends StatelessWidget {
  const FloatingTray({
    required this.index,
    required this.onChanged,
    required this.palette,
    super.key,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final EnxosPalette palette;

  static const _items = [
    (Icons.grid_view_rounded, 'Inventory'),
    (Icons.swap_horiz_rounded, 'Exchange'),
    (Icons.storefront_outlined, 'Store'),
    (Icons.menu_rounded, 'Menu'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Material(
        elevation: 3,
        color: palette.card.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(28),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: palette.border.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: List.generate(_items.length, (i) {
              final selected = index == i;
              final icon = _items[i].$1;
              final label = _items[i].$2;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onChanged(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 22,
                        color: selected
                            ? const Color(0xFF006B7F)
                            : palette.textMuted,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? const Color(0xFF006B7F)
                              : palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
