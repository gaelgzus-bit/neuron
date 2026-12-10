import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/enxos/auth_state.dart';
import '../../core/enxos/dashboard_screen.dart';
import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enx_route.dart';
import '../../core/enxos/enx_router.dart';
import '../../core/enxos/enxos_theme.dart';

class FreeMarketScreen extends StatelessWidget {
  const FreeMarketScreen({
    required this.onLauncherTap,
    this.loggedPub = '',
    super.key,
  });

  final EnxosLauncherCallback onLauncherTap;

  /// id_pub de 12 dígitos de quem está logado. A Store não manda isso.
  /// Opcional: se o chamador não passar, vem da sessão global do enxOS
  /// (AuthState.publicId).
  final String loggedPub;

  @override
  Widget build(BuildContext context) {
    final route = context.watch<EnxRouter>().active;
    final auth = context.watch<AuthState>();
    final isCheckout =
        route?.module == EnxModule.freeMarket && route?.action == 'checkout';

    // Comprador = quem está logado. Prioridade: o que o chamador passou,
    // senão o id_pub da sessão global do enxOS.
    final passed = loggedPub.trim();
    final sessionPub = (auth.publicId ?? '').trim();
    final buyerPub = passed.isNotEmpty ? passed : sessionPub;

    return ModuleHomeScreen(
      module: EnxModule.freeMarket,
      onLauncherTap: onLauncherTap,
      child: isCheckout
          ? _CheckoutSummary(route: route!, loggedPub: buyerPub)
          : null,
    );
  }
}

class _CheckoutSummary extends StatelessWidget {
  const _CheckoutSummary({
    required this.route,
    required this.loggedPub,
  });

  final EnxRoute route;
  final String loggedPub;

  Future<void> _openInasxPayment(BuildContext context) async {
    final params = Map<String, String>.from(route.params);
    final fromRoute = (params['buyer'] ?? '').trim();
    final buyer = fromRoute.isNotEmpty ? fromRoute : loggedPub.trim();
    final seller = (params['seller'] ?? '').trim();
    final value = (params['value'] ?? params['price'] ?? '').trim();
    final idaction = params['idaction'] ?? '';
    final planted = params['planted'] ?? '';
    final kind = (params['kind'] ?? '').trim().isEmpty
        ? 'objah'
        : params['kind']!.trim();

    if (buyer.length != 12 || seller.length != 12 || value.isEmpty) {
      final msg = 'incompleto buyer=' +
          buyer.length.toString() +
          ' seller=' +
          seller.length.toString() +
          ' value=' +
          (value.isEmpty ? 'vazio' : 'ok');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
      return;
    }

    final ms = DateTime.now().millisecondsSinceEpoch.toString();
    final fmExt = 'fm-' + ms;
    final inasxExt = 'mt-' + ms;

    params['buyer'] = buyer;
    params['value'] = value;
    params['kind'] = kind;
    params['idaction'] = idaction;
    params['planted'] = planted;
    params['fm_ext'] = fmExt;
    params['inasx_ext'] = inasxExt;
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
    final fromRoute = (route.params['buyer'] ?? '').trim();
    final buyer = fromRoute.isNotEmpty ? fromRoute : loggedPub.trim();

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
              value: route.price ?? route.params['value'],
              palette: palette,
            ),
            _CheckoutRow(
              label: 'Vendedor',
              value: route.params['seller'],
              palette: palette,
            ),
            _CheckoutRow(
              label: 'Comprador',
              value: buyer,
              palette: palette,
            ),
            const SizedBox(height: 18),
            Text(
              'Revise e continue para pagar com Inasx.',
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