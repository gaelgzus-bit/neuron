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
    final name = (route.params['name'] ?? '').trim();

    return _EnxosPanel(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name.isEmpty ? 'Pagamento FreeMarket' : name,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
         const SizedBox(height: 8),
          _InfoLine(
            label: 'idaction',
            value: route.idaction ?? '—',
            palette: palette,
          ),
          _InfoLine(
            label: 'valor',
            value: route.price ?? '—',
            palette: palette,
          ),
          if ((route.params['seller'] ?? '').isNotEmpty)
            _InfoLine(
              label: 'vendedor',
              value: route.params['seller']!,
              palette: palette,
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _paying ? null : _confirmPay,
            icon: _paying
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.payments_outlined),
            label: Text(_paying ? 'Processando…' : 'Confirmar pagamento'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _paying ? null : _returnToCheckout,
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