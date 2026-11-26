import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/obj_ah_item.dart';

class ObjTile extends StatelessWidget {
  const ObjTile({required this.item, required this.palette, super.key});

  final ObjAhItem item;
  final EnxosPalette palette;

  IconData get _icon {
    switch (item.typeobj) {
      case 'coin':
        return Icons.monetization_on_outlined;
      case 'badge':
        return Icons.verified_outlined;
      case 'pop':
        return Icons.auto_awesome_outlined;
      default:
        return Icons.notes_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.modal,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          // detalhe / use / transfer / burn — próximo bloco
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_icon, color: const Color(0xFF006B7F), size: 22),
              const Spacer(),
              Text(
                item.typeobj,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              if (item.value.isNotEmpty)
                Text(
                  item.value,
                  style: TextStyle(color: palette.textMuted, fontSize: 11),
                ),
              Text(
                item.idaction,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 10,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
