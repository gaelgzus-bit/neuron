import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';

class TypeChips extends StatelessWidget {
  const TypeChips({
    required this.selectedType,
    required this.onSelected,
    required this.palette,
    super.key,
  });

  final String? selectedType;
  final ValueChanged<String?> onSelected;
  final EnxosPalette palette;

  static const _types = ['coin', 'badge', 'text', 'pop'];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _TypeChip(
              label: 'Todos',
              selected: selectedType == null,
              onTap: () => onSelected(null),
              palette: palette,
            ),
            ..._types.map(
              (type) => Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _TypeChip(
                  label: type,
                  selected: selectedType == type,
                  onTap: () => onSelected(type),
                  palette: palette,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.palette,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? const Color(0xFF006B7F)
          : palette.border.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : palette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
