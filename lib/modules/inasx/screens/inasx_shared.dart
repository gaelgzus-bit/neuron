import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';

class InasxPanel extends StatelessWidget {
  const InasxPanel({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor ?? palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

class InasxSectionTitle extends StatelessWidget {
  const InasxSectionTitle({
    required this.title,
    this.trailing,
    super.key,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class InasxInfoLine extends StatelessWidget {
  const InasxInfoLine({
    required this.label,
    required this.value,
    super.key,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 106,
            child: Text(
              label,
              style: TextStyle(color: palette.textMuted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.textBody,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InasxNavigationBar extends StatelessWidget {
  const InasxNavigationBar({
    required this.index,
    required this.onChanged,
    required this.palette,
    super.key,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final EnxosPalette palette;

  static const _destinations = [
    (Icons.dashboard_outlined, Icons.dashboard_rounded, 'Início'),
    (Icons.swap_horiz_rounded, Icons.swap_horiz_rounded, 'Transferir'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Extrato'),
    (Icons.bolt_outlined, Icons.bolt_rounded, 'Mineração'),
  ];

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      height: 64,
      selectedIndex: index,
      onDestinationSelected: onChanged,
      backgroundColor: palette.card,
      indicatorColor: palette.module.withValues(alpha: 0.14),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        for (final destination in _destinations)
          NavigationDestination(
            icon: Icon(destination.$1),
            selectedIcon: Icon(destination.$2),
            label: destination.$3,
          ),
      ],
    );
  }
}

class InasxEmptyState extends StatelessWidget {
  const InasxEmptyState({
    required this.icon,
    required this.title,
    this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        children: [
          Icon(icon, size: 32, color: palette.textMuted),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textMuted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
