import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/enxos/auth_state.dart';
import '../../core/enxos/dashboard_screen.dart';
import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enx_route.dart';
import '../../core/enxos/enx_router.dart';
import '../../core/enxos/enxos_theme.dart';

/// FreeMarket: resumo da compra e handoff para o Inasx.
///
/// A ordem real (fm_order + moneyorder custody) é criada no Inasx com
/// `create_fm_order` — nunca com `submit_inx_ext`. Este screen só valida
/// os params, gera fm_ext / inasx_ext e abre a rota pay do Inasx.
///
/// Dois chamadores usam o mesmo `action: pay`:
/// - Loja ActionHash: sem `gift_post`. O Inasx só cobra.
/// - Presente do Pigeon: com `gift_post`. O Inasx cobra e, no sucesso,
///   devolve `gift-seal` para o Pigeon. Sem `gift_post`, esse retorno
///   não existe.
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

  bool get _isPigeonGift =>
      (route.params['gift_post'] ?? '').trim().isNotEmpty ||
      (route.params['gift_owner'] ?? '').trim().isNotEmpty ||
      (route.params['source'] ?? '').trim().isNotEmpty ||
      (route.params['after_pay'] ?? '').trim() == 'gift-seal';

  Future<void> _openInasxPayment(BuildContext context) async {
    final params = Map<String, String>.from(route.params);
    final fromRoute = (params['buyer'] ?? '').trim();
    final buyer = fromRoute.isNotEmpty ? fromRoute : loggedPub.trim();
    final seller = (params['seller'] ?? '').trim();
    final value = (params['value'] ?? params['price'] ?? '').trim();
    final idaction = (params['idaction'] ?? route.idaction ?? '').trim();
    final planted = (params['planted'] ?? '').trim();
    final kind = (params['kind'] ?? '').trim().isEmpty
        ? 'objah'
        : params['kind']!.trim();
    final giftPost = (params['gift_post'] ?? '').trim();
    final giftOwner = (params['gift_owner'] ?? '').trim();
    final giftPixel = (params['image_pixel'] ?? '').trim();
    final giftSource = (params['source'] ?? '').trim();
    final parsedGiftPost = int.tryParse(giftPost);
    final isGift =
        giftPost.isNotEmpty ||
        giftOwner.isNotEmpty ||
        giftSource.isNotEmpty ||
        (params['after_pay'] ?? '').trim() == 'gift-seal';

    final isValidPublicId = RegExp(r'^\d{12}$');
    if (!isValidPublicId.hasMatch(buyer) ||
        !isValidPublicId.hasMatch(seller) ||
        value.isEmpty) {
      final msg = 'incompleto buyer=${buyer.length} '
          'seller=${seller.length} '
          'value=${value.isEmpty ? 'vazio' : 'ok'}';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
      return;
    }

    if (idaction.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('idaction ausente')),
        );
      }
      return;
    }

    if (isGift && !isValidPublicId.hasMatch(giftOwner)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'id_pub do destinatário deve ter 12 dígitos para o presente.',
            ),
          ),
        );
      }
      return;
    }
    if (isGift && (parsedGiftPost == null || parsedGiftPost <= 0)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('id_post inválido para o presente.')),
        );
      }
      return;
    }

    if (isGift && giftPixel.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('imagepixel do presente ausente')),
        );
      }
      return;
    }

    // Reusa fm/mt se o usuário voltou do Inasx sem pagar.
    var fmExt = (params['fm_ext'] ?? '').trim();
    var inasxExt = (params['inasx_ext'] ?? '').trim();
    if (!RegExp(r'^fm-\d{6,20}$').hasMatch(fmExt) ||
        !RegExp(r'^mt-\d{6,20}$').hasMatch(inasxExt)) {
      final ms = DateTime.now().millisecondsSinceEpoch.toString();
      fmExt = 'fm-$ms';
      inasxExt = 'mt-$ms';
    }

    params['buyer'] = buyer;
    params['seller'] = seller;
    params['value'] = value;
    params['price'] = value;
    params['kind'] = kind;
    params['idaction'] = idaction;
    params['planted'] = planted;
    params['fm_ext'] = fmExt;
    params['inasx_ext'] = inasxExt;
    params['origin_return'] = params['return'] ?? '';
    params['origin_return_ref'] = params['return_ref'] ?? '';
    params['return'] = 'freeMarket';
    params['return_ref'] = 'checkout';

    if (!isGift) {
      params.remove('gift_post');
      params.remove('image_pixel');
      params.remove('source');
      params.remove('after_pay');
    } else {
      params['gift_post'] = giftPost;
      params['image_pixel'] = giftPixel;
      params['source'] = giftSource.isEmpty ? 'buy' : giftSource;
      params['after_pay'] = 'gift-seal';
    }

    // O mesmo pay da loja ActionHash. gift_post só existe no presente.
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
              _isPigeonGift ? 'Presente para o post' : 'Resumo da compra',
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
            if (_isPigeonGift)
              _CheckoutRow(
                label: 'Post',
                value: route.params['gift_post'],
                palette: palette,
              ),
            const SizedBox(height: 18),
            Text(
              _isPigeonGift
                  ? 'O pagamento é o mesmo da loja. O post só recebe o obj.ah depois do Inasx confirmar.'
                  : 'Revise e continue para pagar com Inasx.',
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
