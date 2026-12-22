import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/inasx_models.dart';
import '../state/inasx_state.dart';
import 'inasx_shared.dart';

class InasxMiningScreen extends StatefulWidget {
  const InasxMiningScreen({required this.state, super.key});

  final InasxState state;

  @override
  State<InasxMiningScreen> createState() => _InasxMiningScreenState();
}

class _InasxMiningScreenState extends State<InasxMiningScreen> {
  final _formKey = GlobalKey<FormState>();
  final _targetController = TextEditingController();
  final _hashController = TextEditingController();
  final _seedController = TextEditingController();
  final _rewardController = TextEditingController(text: '0.00000000');
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _syncTarget();
  }

  @override
  void didUpdateWidget(covariant InasxMiningScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTarget();
  }

  void _syncTarget() {
    if (_targetController.text.isEmpty && widget.state.idInasx.isNotEmpty) {
      _targetController.text = widget.state.idInasx;
    }
  }

  @override
  void dispose() {
    _targetController.dispose();
    _hashController.dispose();
    _seedController.dispose();
    _rewardController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await widget.state.recordMine(
        targetId: _targetController.text,
        actionHash: _hashController.text,
        clientSeed: _seedController.text,
        reward: _rewardController.text,
      );
      if (!mounted) return;
      _hashController.clear();
      _seedController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mineração registrada com sucesso.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final entries = widget.state.mineEntries;
    return ListView(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 18),
      children: [
        InasxPanel(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const InasxSectionTitle(title: 'Registrar mineração'),
                const SizedBox(height: 6),
                Text(
                  'Informe os dados da prova validada para registrar a recompensa.',
                  style: TextStyle(color: palette.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _targetController,
                  decoration: const InputDecoration(
                    labelText: 'ID Inasx de destino',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: _requiredField,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _hashController,
                  decoration: const InputDecoration(
                    labelText: 'Hash da ação',
                    prefixIcon: Icon(Icons.tag_rounded),
                  ),
                  validator: _requiredField,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _seedController,
                  decoration: const InputDecoration(
                    labelText: 'Client seed',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                  validator: _requiredField,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _rewardController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Recompensa',
                    prefixIcon: Icon(Icons.bolt_rounded),
                    suffixText: 'INX',
                  ),
                  validator: (value) {
                    final reward = double.tryParse((value ?? '').trim());
                    if (reward == null || !reward.isFinite || reward < 0) {
                      return 'Informe uma recompensa numérica válida.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.bolt_rounded),
                    label: Text(
                      _submitting ? 'Registrando…' : 'Registrar prova',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        InasxPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InasxSectionTitle(
                title: 'Histórico de mineração',
                trailing: Text(
                  '${entries.length}',
                  style: TextStyle(color: palette.textMuted, fontSize: 12),
                ),
              ),
              const SizedBox(height: 8),
              if (entries.isEmpty)
                const InasxEmptyState(
                  icon: Icons.bolt_outlined,
                  title: 'Nenhum registro de mineração',
                )
              else
                ...entries.map(_MiningEntry.new),
            ],
          ),
        ),
      ],
    );
  }

  String? _requiredField(String? value) =>
      value == null || value.trim().isEmpty ? 'Campo obrigatório.' : null;
}

class _MiningEntry extends StatelessWidget {
  const _MiningEntry(this.entry);

  final InasxMineEntry entry;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: palette.module.withValues(alpha: 0.1),
        child: Icon(Icons.bolt_rounded, color: palette.module, size: 19),
      ),
      title: Text(
        '${entry.reward.toStringAsFixed(8)} INX',
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        '${entry.status} · ${entry.createdAt?.toLocal() ?? 'Data indisponível'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.textMuted, fontSize: 11),
      ),
      trailing: const Icon(Icons.check_circle_outline, size: 18),
    );
  }
}
