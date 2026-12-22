import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/enxos/enx_module.dart';
import '../../../core/enxos/enx_route.dart';
import '../../../core/enxos/enx_router.dart';
import '../../../core/enxos/enxos_theme.dart';
import '../state/inasx_state.dart';
import 'inasx_shared.dart';

class InasxPaymentScreen extends StatefulWidget {
  const InasxPaymentScreen({required this.route, super.key});

  final EnxRoute route;

  @override
  State<InasxPaymentScreen> createState() => _InasxPaymentScreenState();
}

class _InasxPaymentScreenState extends State<InasxPaymentScreen> {
  bool _busy = false;
  String? _statusMsg;

  EnxRoute get route => widget.route;

  Future<void> _returnToCheckout() async {
    final params = Map<String, String>.from(route.params);
    final originalReturn = params.remove('origin_return');
    final originalReturnRef = params.remove('origin_return_ref');
    params.remove('return_ref');
    if (originalReturn == null || originalReturn.isEmpty) {
      params.remove('return');
    } else {
      params['return'] = originalReturn;
    }
    if (originalReturnRef != null && originalReturnRef.isNotEmpty) {
      params['return_ref'] = originalReturnRef;
    }

    await context.read<EnxRouter>().open(
      EnxRoute(
        module: EnxModule.freeMarket,
        action: 'checkout',
        params: params,
      ),
    );
  }

  Future<void> _confirmPayment() async {
    final params = route.params;
    final fmExt = (params['fm_ext'] ?? '').trim();
    final inasxExt = (params['inasx_ext'] ?? '').trim();
    final idaction = (params['idaction'] ?? route.idaction ?? '').trim();
    final value =
        (params['value'] ?? params['price'] ?? route.price ?? '').trim();
    final seller = (params['seller'] ?? '').trim();
    final buyer = (params['buyer'] ?? '').trim();
    final deliverTo = (params['gift_owner'] ?? '').trim();
    final giftPost = (params['gift_post'] ?? '').trim();
    final isGift =
        (params['after_pay'] ?? '').trim() == 'gift-seal' ||
        deliverTo.isNotEmpty ||
        giftPost.isNotEmpty;
    final kind = (params['kind'] ?? '').trim().isEmpty
        ? 'objah'
        : params['kind']!.trim();

    if (!RegExp(r'^fm-\d{6,20}$').hasMatch(fmExt) ||
        !RegExp(r'^mt-\d{6,20}$').hasMatch(inasxExt)) {
      setState(
        () => _statusMsg = 'fm_ext / inasx_ext inválidos. Volte ao checkout.',
      );
      return;
    }
    if (idaction.isEmpty || value.isEmpty) {
      setState(() => _statusMsg = 'idaction ou valor ausente.');
      return;
    }
    final parsedGiftPost = int.tryParse(giftPost);
    if (isGift && !RegExp(r'^\d{12}$').hasMatch(deliverTo)) {
      setState(
        () => _statusMsg = 'id_pub do presenteado deve ter 12 dígitos.',
      );
      return;
    }
    if (isGift && (parsedGiftPost == null || parsedGiftPost <= 0)) {
      setState(() => _statusMsg = 'id_post do presente deve ser positivo.');
      return;
    }

    setState(() {
      _busy = true;
      _statusMsg = null;
    });

    try {
      final result = await context.read<InasxState>().createFmOrder(
        fmExt: fmExt,
        inasxExt: inasxExt,
        idaction: idaction,
        value: value,
        buyer: buyer,
        seller: seller,
        kind: kind,
        deliverTo: deliverTo,
        giftPost: giftPost,
      );

      final msg =
          result['message']?.toString() ??
          (result['duplicate'] == true
              ? 'Ordem já registrada.'
              : 'Ordem registrada. O Job finaliza em instantes.');

      if (!mounted) return;
      setState(() => _statusMsg = msg);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

      final afterPay = (params['after_pay'] ?? '').trim();
      if (afterPay == 'gift-seal' && giftPost.isNotEmpty) {
        await context.read<EnxRouter>().open(
          EnxRoute(
            module: EnxModule.pigeon,
            action: 'gift-seal',
            params: {
              'gift_post': giftPost,
              'image_pixel': (params['image_pixel'] ?? '').trim(),
              'idaction': idaction,
              'source': (params['source'] ?? 'buy').trim(),
              'gift_owner': (params['gift_owner'] ?? '').trim(),
              'author_pru': (params['author_pru'] ?? '').trim(),
            },
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      final message = error.toString();
      setState(() => _statusMsg = message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final value =
        route.price ?? route.params['value'] ?? route.params['price'] ?? '—';
    return InasxPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InasxSectionTitle(title: 'Pagamento FreeMarket'),
          const SizedBox(height: 8),
          Text(
            'A confirmação cria a ordem de pagamento em custódia. '
            'O MoneyTrail e o Job FreeMarket concluem o processamento.',
            style: TextStyle(color: palette.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          InasxInfoLine(
            label: 'ID da ação',
            value: route.idaction ?? route.params['idaction'] ?? '—',
          ),
          InasxInfoLine(label: 'Valor', value: '$value INX'),
          InasxInfoLine(label: 'Vendedor', value: route.params['seller'] ?? '—'),
          InasxInfoLine(label: 'Comprador', value: route.params['buyer'] ?? '—'),
          InasxInfoLine(label: 'Ordem FreeMarket', value: route.params['fm_ext'] ?? '—'),
          InasxInfoLine(label: 'Ordem Inasx', value: route.params['inasx_ext'] ?? '—'),
          if (_statusMsg != null) ...[
            const SizedBox(height: 10),
            Text(
              _statusMsg!,
              style: TextStyle(color: palette.module, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _confirmPayment,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.lock_outline_rounded),
            label: Text(_busy ? 'Registrando…' : 'Confirmar pagamento'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _returnToCheckout,
            child: const Text('Voltar ao checkout'),
          ),
        ],
      ),
    );
  }
}
