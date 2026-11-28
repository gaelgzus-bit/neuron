import 'package:flutter/material.dart';

import '../../../core/enxos/enx_module.dart';
import '../../../core/enxos/enxos_theme.dart';
import '../provider/actionhash_state.dart';
import '../widgets/floating_tray.dart';
import 'exchange_view.dart';
import 'inventory_view.dart';
import 'menu_view.dart';
import 'store_view.dart';

class ActionHashBody extends StatefulWidget {
  const ActionHashBody({required this.onLauncherTap, super.key});

  final EnxosLauncherCallback onLauncherTap;

  @override
  State<ActionHashBody> createState() => _ActionHashBodyState();
}

class _ActionHashBodyState extends State<ActionHashBody> {
  late final ActionHashState _state = ActionHashState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);

    return AnimatedBuilder(
      animation: _state,
      builder: (context, _) => Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _state.selectedTab,
              children: [
                InventoryView(
                  items: _state.items,
                  typeFilter: _state.typeFilter,
                  onTypeFilter: _state.setTypeFilter,
                  palette: palette,
                ),
                ExchangeView(palette: palette),
                StoreView(palette: palette),
                MenuView(
                  palette: palette,
                  onLauncherTap: widget.onLauncherTap,
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingTray(
              index: _state.selectedTab,
              onChanged: _state.selectTab,
              palette: palette,
            ),
          ),
        ],
      ),
    );
  }
}
