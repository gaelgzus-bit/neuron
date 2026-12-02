import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/obj_ah_item.dart';
import 'obj_tile.dart';

class DaySection extends StatelessWidget {
  const DaySection({
    required this.label,
    required this.items,
    required this.palette,
    required this.onExecute,
    super.key,
  });

  final String label;
  final List<ObjAhItem> items;
  final EnxosPalette palette;
  final ObjAhExecuteCallback onExecute;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          child: Text(
            label,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) =>
              ObjTile(
                item: items[index],
                palette: palette,
                onExecute: onExecute,
              ),
        ),
      ],
    );
  }
}
