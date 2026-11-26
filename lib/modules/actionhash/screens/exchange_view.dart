import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';

class ExchangeView extends StatelessWidget {
  const ExchangeView({required this.palette, super.key});

  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.construction_rounded, size: 40, color: palette.textMuted),
            const SizedBox(height: 12),
            Text(
              'Exchange',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Troca e transferência de obj.ah',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textMuted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
