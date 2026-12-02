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
  late final ActionHashState _state = ActionHashState(
    repository: _UnconfiguredActionHashRepository(),
  );

  @override
  void initState() {
    super.initState();
    _state.load();
  }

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
      builder: (context, _) {
        if (_state.loading && _state.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (_state.error != null && _state.items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _state.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _state.load,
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
                index: _state.selectedTab,
                children: [
                  InventoryView(
                    items: _state.inventoryItems,
                    typeFilter: _state.typeFilter,
                    onTypeFilter: _state.setTypeFilter,
                    dateMode: _state.dateMode,
                    onToggleDate: _state.toggleDateMode,
                    palette: palette,
                    onRefresh: _state.load,
                  ),
                  ExchangeView(palette: palette),
                  StoreView(
                    items: _state.storeItems,
                    palette: palette,
                    onRefresh: _state.load,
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
                index: _state.selectedTab,
                onChanged: _state.selectTab,
                palette: palette,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _UnconfiguredActionHashRepository implements ActionHashRepository {
  @override
  Future<List<Map<String, dynamic>>> fetchActionHashRows() async {
    throw StateError(
      'A fonte real de dados do ActionHash ainda não está conectada.',
    );
  }
}