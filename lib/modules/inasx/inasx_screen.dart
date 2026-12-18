import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/enxos/dashboard_screen.dart';
import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enx_route.dart';
import '../../core/enxos/enx_router.dart';
import '../../core/enxos/enxos_theme.dart';
import 'models/inasx_models.dart';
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
  final _peerController = TextEditingController();
  final _amountController = TextEditingController();
  String _txType = 'transfer';

  final _targetController = TextEditingController();
  final _hashController = TextEditingController();
  final _seedController = TextEditingController();
  final _rewardController = TextEditingController(text: '0.00000000');

  bool _submitting = false;

  InasxState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    _s.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_s.idInasx.isNotEmpty && _targetController.text.isEmpty) {
        _targetController.text = _s.idInasx;
      }
      if (_s.profile == null && !_s.loading) {
        _s.load();
      }
    });
  }

  @override
  void dispose() {
    _s.removeListener(_onStateChanged);
    _peerController.dispose();
    _amountController.dispose();
    _targetController.dispose();
    _hashController.dispose();
    _seedController.dispose();
    _rewardController.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (_targetController.text.isEmpty && _s.idInasx.isNotEmpty) {
      _targetController.text = _s.idInasx;
    }
    if (mounted) setState(() {});
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handleLoad() async {
    await _s.load();
    if (_s.error != null) {
      _snack(_s.error!);
    }
  }

  Future<void> _handleTransfer() async {
    setState(() => _submitting = true);
    try {
      await _s.submitTransfer(
        peerId: _peerController.text,
        amount: _amountController.text,
        txType: _txType,
      );
      _amountController.clear();
      _snack('Movimentação enviada com sucesso.');
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleMine() async {
    final target = _targetController.text.trim().isNotEmpty
        ? _targetController.text.trim()
        : _s.idInasx;

    setState(() => _submitting = true);
    try {
      await _s.recordMine(
        targetId: target,
        actionHash: _hashController.text,
        clientSeed: _seedController.text,
        reward: _rewardController.text,
      );
      _hashController.clear();
      _seedController.clear();
      _snack('Mineração registrada com sucesso.');
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final InasxUronProfile? profile = _s.profile;
    final InasxMetrics? metrics = _s.metrics;
    final List<InasxExtEntry> ext = _s.extEntries;
    final List<InasxMineEntry> mine = _s.mineEntries;
    final busy = _s.loading || _submitting;

    return RefreshIndicator(
      onRefresh: _handleLoad,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
        children: [
          if (widget.payRoute != null) ...[
            _InasxPayRoutePanel(route: widget.payRoute!),
            const SizedBox(height: 10),
          ],
          if (_s.loading) ...[
            LinearProgressIndicator(color: palette.module),
            const SizedBox(height: 10),
          ],
          if (_s.error != null) ...[
            _EnxosPanel(
              palette: palette,
              borderColor: palette.badgeMessage,
              child: Text(
                _s.error!,
                style: TextStyle(color: palette.badgeMessage, fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),
          ],
          _EnxosPanel(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Uron (inx_urons)',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    IconButton(
                      onPressed: busy ? null : _handleLoad,
                      icon: Icon(
                        Icons.refresh,
                        color: palette.textPrimary,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (profile == null)
                  Text(
                    'Sem perfil carregado.',
                    style: TextStyle(color: palette.textMuted, fontSize: 13),
                  )
                else ...[
                  _InfoLine(
                    label: 'id_inasx',
                    value: profile.idInasx,
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'id_pub',
                    value: profile.idPub,
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'saldo inx',
                    value: profile.inx.toStringAsFixed(8),
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'stamp / flags',
                    value: '${profile.stamp} / ${profile.flags}',
                    palette: palette,
                  ),
                  if (profile.keywords != null && profile.keywords!.isNotEmpty)
                    _InfoLine(
                      label: 'keywords',
                      value: profile.keywords!,
                      palette: palette,
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          _EnxosPanel(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Métricas (inx_metrics)',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                if (metrics == null)
                  Text(
                    'Sem métricas carregadas.',
                    style: TextStyle(color: palette.textMuted, fontSize: 13),
                  )
                else ...[
                  _InfoLine(
                    label: 'supply',
                    value: metrics.supply,
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'moved',
                    value: metrics.moved,
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'burned',
                    value: metrics.burned,
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'emitted_proof',
                    value: metrics.emittedProof,
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'emitted_reserve',
                    value: metrics.emittedReserve,
                    palette: palette,
                  ),
                  _InfoLine(
                    label: 'cap_units',
                    value: metrics.capUnits,
                    palette: palette,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Transfer manual — NÃO usar para compra FreeMarket (use o painel pay).
          _EnxosPanel(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Movimentação (submit_inx_ext)',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Só transfer/burn manuais. Compra obj.ah = painel FreeMarket acima.',
                  style: TextStyle(color: palette.textMuted, fontSize: 11),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _peerController,
                  style: TextStyle(color: palette.textBody),
                  decoration: const InputDecoration(
                    labelText: 'peer_id',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(color: palette.textBody),
                  decoration: const InputDecoration(
                    labelText: 'amount',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _txType,
                  dropdownColor: palette.modal,
                  style: TextStyle(color: palette.textBody),
                  decoration: const InputDecoration(
                    labelText: 'tx_type',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'transfer', child: Text('transfer')),
                    DropdownMenuItem(value: 'burn', child: Text('burn')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _txType = v);
                  },
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : _handleTransfer,
                    child: const Text('Enviar movimentação'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _EnxosPanel(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mineração (record_inx_mine)',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _targetController,
                  style: TextStyle(color: palette.textBody),
                  decoration: const InputDecoration(
                    labelText: 'target_id (id_inasx)',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _hashController,
                  style: TextStyle(color: palette.textBody),
                  decoration: const InputDecoration(
                    labelText: 'action_hash',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _seedController,
                  style: TextStyle(color: palette.textBody),
                  decoration: const InputDecoration(
                    labelText: 'client_seed',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _rewardController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(color: palette.textBody),
                  decoration: const InputDecoration(
                    labelText: 'reward',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : _handleMine,
                    child: const Text('Registrar mineração'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _EnxosPanel(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Extrato (inx_ext) · ${ext.length}',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                if (ext.isEmpty)
                  Text(
                    'Sem movimentações.',
                    style: TextStyle(color: palette.textMuted, fontSize: 13),
                  )
                else
                  ...ext.take(20).map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '#${e.id} ${e.txType} ${e.amount} → ${e.peerId}',
                            style: TextStyle(
                              color: palette.textBody,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _EnxosPanel(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mineração (inx_mine) · ${mine.length}',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                if (mine.isEmpty)
                  Text(
                    'Sem registros de mineração.',
                    style: TextStyle(color: palette.textMuted, fontSize: 13),
                  )
                else
                  ...mine.take(20).map(
                        (m) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '#${m.id} ${m.status} reward=${m.reward}',
                            style: TextStyle(
                              color: palette.textBody,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Painel FreeMarket pay → create_fm_order (NUNCA submit_inx_ext)
// =============================================================================

class _InasxPayRoutePanel extends StatefulWidget {
  const _InasxPayRoutePanel({required this.route});

  final EnxRoute route;

  @override
  State<_InasxPayRoutePanel> createState() => _InasxPayRoutePanelState();
}

class _InasxPayRoutePanelState extends State<_InasxPayRoutePanel> {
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
      final state = context.read<InasxState>();
      final result = await state.createFmOrder(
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

      final msg = result['message']?.toString() ??
          (result['duplicate'] == true
              ? 'Ordem já registrada.'
              : 'Ordem registrada. O Job finaliza em instantes.');

      if (!mounted) return;
      setState(() => _statusMsg = msg);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

      // Presente do Pigeon: devolve gift-seal com o id_pub do presenteado.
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
    } catch (e) {
      if (!mounted) return;
      final err = e.toString();
      setState(() => _statusMsg = err);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final value =
        route.price ?? route.params['value'] ?? route.params['price'] ?? '—';
    final seller = route.params['seller'] ?? '—';
    final buyer = route.params['buyer'] ?? '—';
    final fmExt = route.params['fm_ext'] ?? '—';
    final inasxExt = route.params['inasx_ext'] ?? '—';

    return _EnxosPanel(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pagamento FreeMarket',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          _InfoLine(
            label: 'idaction',
            value: route.idaction ?? route.params['idaction'] ?? '—',
            palette: palette,
          ),
          _InfoLine(label: 'valor', value: value, palette: palette),
          _InfoLine(label: 'vendedor', value: seller, palette: palette),
          _InfoLine(label: 'comprador', value: buyer, palette: palette),
          _InfoLine(label: 'fm_ext', value: fmExt, palette: palette),
          _InfoLine(label: 'inasx_ext', value: inasxExt, palette: palette),
          const SizedBox(height: 10),
          Text(
            'Confirmar registra a ordem (create_fm_order).\n'
            'MoneyTrail + FreeMarket Job concluem o restante.',
            style: TextStyle(color: palette.textMuted, fontSize: 12),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 8),
            Text(
              _statusMsg!,
              style: TextStyle(color: palette.module, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _confirmPayment,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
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

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(color: palette.textSecondary, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.textBody,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnxosPanel extends StatelessWidget {
  const _EnxosPanel({
    required this.palette,
    required this.child,
    this.borderColor,
  });

  final EnxosPalette palette;
  final Widget child;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor ?? palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}
