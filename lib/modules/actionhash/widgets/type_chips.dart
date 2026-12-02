import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';

class TypeChips extends StatelessWidget {
  const TypeChips({
    required this.selectedType,
    required this.onSelected,
    required this.dateMode,
    required this.onToggleDate,
    required this.palette,
    super.key,
  });

  final String? selectedType;
  final ValueChanged<String?> onSelected;
  final bool dateMode;
  final VoidCallback onToggleDate;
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
              label: dateMode ? 'date' : 'todos',
              selected: dateMode || selectedType == null,
              onTap: onToggleDate,
              palette: palette,
            ),
            ..._types.map(
              (type) => Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _TypeChip(
                  label: type,
                  selected: !dateMode && selectedType == type,
                  onTap: () => onSelected(type),
                  palette: palette,
                  enabled: !dateMode,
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
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final EnxosPalette palette;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? const Color(0xFF006B7F)
          : palette.border.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: enabled ? onTap : null,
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
