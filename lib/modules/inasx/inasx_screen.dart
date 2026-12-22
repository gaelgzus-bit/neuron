import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/enxos/dashboard_screen.dart';
import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enx_route.dart';
import '../../core/enxos/enx_router.dart';
import '../../core/enxos/enxos_theme.dart';
import 'screens/inasx_dashboard_screen.dart';
import 'screens/inasx_mining_screen.dart';
import 'screens/inasx_payment_screen.dart';
import 'screens/inasx_shared.dart';
import 'screens/inasx_statement_screen.dart';
import 'screens/inasx_transfer_screen.dart';
import 'state/inasx_state.dart';

class InasxScreen extends StatelessWidget {
  const InasxScreen({
    required this.onLauncherTap,
    this.state,
    super.key,
  });

  final EnxosLauncherCallback onLauncherTap;
  final InasxState? state;

  @override
  Widget build(BuildContext context) {
    final moduleState = state ?? context.watch<InasxState>();
    final activeRoute = context.watch<EnxRouter>().active;
    final payRoute =
        activeRoute?.module == EnxModule.inasx && activeRoute?.action == 'pay'
        ? activeRoute
        : null;

    return ModuleHomeScreen(
      module: EnxModule.inasx,
      onLauncherTap: onLauncherTap,
      child: InasxModuleBody(state: moduleState, payRoute: payRoute),
    );
  }
}

class InasxModuleBody extends StatefulWidget {
  const InasxModuleBody({
    required this.state,
    this.payRoute,
    super.key,
  });

  final InasxState state;
  final EnxRoute? payRoute;

  @override
  State<InasxModuleBody> createState() => _InasxModuleBodyState();
}

class _InasxModuleBodyState extends State<InasxModuleBody> {
  InasxState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _state.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_state.profile == null && !_state.loading) {
        _state.load();
      }
    });
  }

  @override
  void didUpdateWidget(covariant InasxModuleBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChanged);
      _state.addListener(_onStateChanged);
    }
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    await _state.load();
    if (mounted && _state.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_state.error!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final selectedTab = _state.selectedTab;
    final payRoute = widget.payRoute;
    const titles = ['Visão geral', 'Transferir', 'Extrato', 'Mineração'];
    const subtitles = [
      'Seu saldo e a atividade recente',
      'Envie ou queime INX',
      'Acompanhe suas movimentações',
      'Registros de mineração',
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: palette.module.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: palette.module,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payRoute == null ? titles[selectedTab] : 'Pagamento',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      payRoute == null
                          ? subtitles[selectedTab]
                          : 'Confirme sua compra do FreeMarket',
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Atualizar dados',
                onPressed: _state.loading ? null : _refresh,
                icon: Icon(Icons.refresh_rounded, color: palette.textSecondary),
              ),
            ],
          ),
        ),
        if (_state.loading) ...[
          LinearProgressIndicator(
            minHeight: 2,
            color: palette.module,
            backgroundColor: palette.module.withValues(alpha: 0.12),
          ),
          const SizedBox(height: 8),
        ],
        if (_state.error != null) ...[
          InasxPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            borderColor: palette.badgeMessage.withValues(alpha: 0.35),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 18,
                  color: palette.badgeMessage,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _state.error!,
                    style: TextStyle(
                      color: palette.badgeMessage,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Expanded(
          child: payRoute != null
              ? SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InasxPaymentScreen(route: payRoute),
                )
              : IndexedStack(
                  index: selectedTab,
                  children: [
                    InasxDashboardScreen(
                      state: _state,
                      onRefresh: _refresh,
                      onTransferTap: () => _state.selectTab(1),
                    ),
                    InasxTransferScreen(state: _state),
                    InasxStatementScreen(
                      state: _state,
                      onRefresh: _refresh,
                    ),
                    InasxMiningScreen(state: _state),
                  ],
                ),
        ),
        if (payRoute == null)
          InasxNavigationBar(
            index: selectedTab,
            onChanged: _state.selectTab,
            palette: palette,
          ),
      ],
    );
  }
}
