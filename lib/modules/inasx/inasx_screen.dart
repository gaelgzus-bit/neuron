import 'package:flutter/material.dart';

import '../../core/enxos/dashboard_screen.dart';
import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enxos_theme.dart';
import 'models/inasx_models.dart';
import 'state/inasx_state.dart';

const _fallbackPalette = EnxosPalette(
  page: Color(0xFF0B0C10),
  card: Color(0xFF111216),
  modal: Color(0xFF181A20),
  border: Color(0xFF262932),
  borderAvatar: Color(0xFF323744),
  input: Color(0xFF14161C),
  inputBorder: Color(0xFF2C303C),
  module: Color(0xFF13151B),
  moduleHover: Color(0xFF1B1E26),
  buttonHover: Color(0xFF005666),
  shadow: Color(0x66000000),
  badgeFeed: Color(0xFF006B7F),
  badgeMessage: Color(0xFF0F766E),
  textBody: Colors.white,
  textSecondary: Color(0xFF9AA1B2),
);

EnxosPalette _resolvePalette(BuildContext context) {
  return Theme.of(context).extension<EnxosPalette>() ?? _fallbackPalette;
}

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
    return ModuleHomeScreen(
      module: EnxModule.inasx,
      onLauncherTap: onLauncherTap,
      child: state == null
          ? const _InasxMissingStateBanner()
          : InasxModuleBody(state: state!),
    );
  }
}

class _InasxMissingStateBanner extends StatelessWidget {
  const _InasxMissingStateBanner();

  @override
  Widget build(BuildContext context) {
    final palette = _resolvePalette(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          'InasxState não conectado ao módulo.',
          style: TextStyle(color: palette.textSecondary, fontSize: 13),
        ),
      ),
    );
  }
}

class InasxModuleBody extends StatefulWidget {
  const InasxModuleBody({
    required this.state,
    super.key,
  });

  final InasxState state;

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
    final palette = _resolvePalette(context);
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
          if (_s.loading) ...[
            const LinearProgressIndicator(color: Color(0xFF006B7F)),
            const SizedBox(height: 10),
          ],
          if (_s.error != null) ...[
            _EnxosPanel(
              palette: palette,
              borderColor: Colors.redAccent,
              child: Text(
                _s.error!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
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
                        color: palette.textBody,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    IconButton(
                      onPressed: busy ? null : _handleLoad,
                      icon: Icon(
                        Icons.refresh,
                        color: palette.textBody,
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
                    style: TextStyle(color: palette.textSecondary, fontSize: 13),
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
                    color: palette.textBody,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                if (metrics == null)
                  Text(
                    'Sem métricas carregadas.',
                    style: TextStyle(color: palette.textSecondary, fontSize: 13),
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

          _EnxosPanel(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Movimentação (submit_inx_ext)',
                  style: TextStyle(
                    color: palette.textBody,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _peerController,
                  style: TextStyle(color: palette.textBody),
                  decoration: InputDecoration(
                    labelText: 'peer_id',
                    labelStyle: TextStyle(color: palette.textSecondary),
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
                  decoration: InputDecoration(
                    labelText: 'amount',
                    labelStyle: TextStyle(color: palette.textSecondary),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _txType,
                  dropdownColor: palette.modal,
                  style: TextStyle(color: palette.textBody),
                  decoration: InputDecoration(
                    labelText: 'tx_type',
                    labelStyle: TextStyle(color: palette.textSecondary),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'transfer', child: Text('transfer')),
                    DropdownMenuItem(value: 'burn', child: Text('burn')),
                    DropdownMenuItem(value: 'pay', child: Text('pay')),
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
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF006B7F),
                      foregroundColor: Colors.white,
                    ),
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
                    color: palette.textBody,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _targetController,
                  style: TextStyle(color: palette.textBody),
                  decoration: InputDecoration(
                    labelText: 'target_id (id_inasx)',
                    labelStyle: TextStyle(color: palette.textSecondary),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _hashController,
                  style: TextStyle(color: palette.textBody),
                  decoration: InputDecoration(
                    labelText: 'action_hash',
                    labelStyle: TextStyle(color: palette.textSecondary),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _seedController,
                  style: TextStyle(color: palette.textBody),
                  decoration: InputDecoration(
                    labelText: 'client_seed',
                    labelStyle: TextStyle(color: palette.textSecondary),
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
                  decoration: InputDecoration(
                    labelText: 'reward',
                    labelStyle: TextStyle(color: palette.textSecondary),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : _handleMine,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF006B7F),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Registrar mine'),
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
                  'Extrato inx_ext (${ext.length})',
                  style: TextStyle(
                    color: palette.textBody,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                if (ext.isEmpty)
                  Text(
                    'Sem registros em inx_ext.',
                    style: TextStyle(color: palette.textSecondary, fontSize: 13),
                  )
                else
                  ...ext.map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '#${e.id} [${e.txType}] ${e.amount} | ${e.ownerId} -> ${e.peerId} (tx:${e.txId})',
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
                  'Minerações inx_mine (${mine.length})',
                  style: TextStyle(
                    color: palette.textBody,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                if (mine.isEmpty)
                  Text(
                    'Sem registros em inx_mine.',
                    style: TextStyle(color: palette.textSecondary, fontSize: 13),
                  )
                else
                  ...mine.map(
                    (m) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '#${m.id} [${m.status}] reward:${m.reward} | seed:${m.clientSeed} | hash:${m.actionHash}',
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
      ),
      child: child,
    );
  }
}
