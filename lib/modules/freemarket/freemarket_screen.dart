import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/enxos/dashboard_screen.dart';
import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enx_route.dart';
import '../../core/enxos/enx_router.dart';
import '../../core/enxos/enxos_theme.dart';

class FreeMarketScreen extends StatelessWidget {
  const FreeMarketScreen({required this.onLauncherTap, super.key});

  final EnxosLauncherCallback onLauncherTap;

  @override
  Widget build(BuildContext context) {
    final route = context.watch<EnxRouter>().active;
    final isCheckout =
        route?.module == EnxModule.freeMarket && route?.action == 'checkout';

    return ModuleHomeScreen(
      module: EnxModule.freeMarket,
      onLauncherTap: onLauncherTap,
      child: isCheckout ? _CheckoutSummary(route: route!) : null,
    );
  }
}

class _CheckoutSummary extends StatelessWidget {
  const _CheckoutSummary({required this.route});

  final EnxRoute route;

  Future<void> _openInasxPayment(BuildContext context) async {
    final params = Map<String, String>.from(route.params);
    params['origin_return'] = params['return'] ?? '';
    params['origin_return_ref'] = params['return_ref'] ?? '';
    params['return'] = 'freeMarket';
    params['return_ref'] = 'checkout';

    await context.read<EnxRouter>().open(
      EnxRoute(
        module: EnxModule.inasx,
        action: 'pay',
        params: params,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.shopping_bag_outlined,
              size: 48,
              color: palette.module,
            ),
            const SizedBox(height: 16),
            Text(
              'Resumo da compra',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            _CheckoutRow(
              label: 'idaction',
              value: route.idaction,
              palette: palette,
            ),
            _CheckoutRow(
              label: 'Preço',
              value: route.price,
              palette: palette,
            ),
            _CheckoutRow(
              label: 'Vendedor',
              value: route.params['seller'],
              palette: palette,
            ),
            const SizedBox(height: 18),
            Text(
  'Revise e continue para pagar com Inasx.',
  textAlign: TextAlign.center,
  style: TextStyle(color: palette.textMuted, fontSize: 14),
),
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textMuted, fontSize: 14),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _openInasxPayment(context),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Continuar para Inasx'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckoutRow extends StatelessWidget {
  const _CheckoutRow({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String? value;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(color: palette.textMuted, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value == null || value!.isEmpty ? '—' : value!,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}