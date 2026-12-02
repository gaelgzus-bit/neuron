import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/enxos/enx_module.dart';
import '../../../core/enxos/enxos_theme.dart';
import '../../../core/enxos/module_state.dart';
import '../provider/actionhash_repository.dart';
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
  ActionHashState? _state;

  @override
  void initState() {
    super.initState();
    final modules = context.read<ModuleState>();
    final state = ActionHashState(
      repository: CacheActionHashRepository(
        cookie: () => modules.sessionCookieFor(EnxModule.actionHash),
      ),
    );
    _state = state;
    state.load();
  }

  @override
  void dispose() {
    _state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final state = _state;
    if (state == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        if (state.loading && state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.error != null && state.items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    state.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: state.load,
                    child: const Text('Tentar de novo'),
                  ),
                ],
              ),
            ),
          );
        }

        return Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(
                index: state.selectedTab,
                children: [
                  InventoryView(
                    items: state.inventoryItems,
                    typeFilter: state.typeFilter,
                    onTypeFilter: state.setTypeFilter,
                    dateMode: state.dateMode,
                    onToggleDate: state.toggleDateMode,
                    palette: palette,
                    onExecute: state.executeItem,
                    onRefresh: state.load,
                  ),
                  ExchangeView(palette: palette),
                  StoreView(
                    items: state.storeItems,
                    palette: palette,
                    onRefresh: state.load,
                  ),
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
                index: state.selectedTab,
                onChanged: state.selectTab,
                palette: palette,
              ),
            ),
          ],
        );
      },
    );
  }
}