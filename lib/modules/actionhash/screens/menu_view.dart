import 'package:flutter/material.dart';

import '../../../core/enxos/enx_module.dart';
import '../../../core/enxos/enxos_theme.dart';

class MenuView extends StatelessWidget {
  const MenuView({
    required this.palette,
    required this.onLauncherTap,
    super.key,
  });

  final EnxosPalette palette;
  final EnxosLauncherCallback onLauncherTap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        ListTile(
          leading: Icon(Icons.home_outlined, color: palette.textPrimary),
          title: Text(
            'Voltar ao enxOS',
            style: TextStyle(color: palette.textPrimary),
          ),
          onTap: () => onLauncherTap(null),
        ),
        ListTile(
          leading: Icon(Icons.info_outline, color: palette.textPrimary),
          title: Text(
            'Sobre ActionHash',
            style: TextStyle(color: palette.textPrimary),
          ),
          subtitle: Text(
            'Inventário, troca e loja de Objetos ActionHash',
            style: TextStyle(color: palette.textMuted),
          ),
        ),
      ],
    );
  }
}
