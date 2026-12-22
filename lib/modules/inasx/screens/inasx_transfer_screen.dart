import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../state/inasx_state.dart';
import 'inasx_shared.dart';

class InasxTransferScreen extends StatefulWidget {
  const InasxTransferScreen({required this.state, super.key});

  final InasxState state;

  @override
  State<InasxTransferScreen> createState() => _InasxTransferScreenState();
}

class _InasxTransferScreenState extends State<InasxTransferScreen> {
  final _formKey = GlobalKey<FormState>();
  final _peerController = TextEditingController();
  final _amountController = TextEditingController();
  String _txType = 'transfer';
  bool _submitting = false;

  @override
  void dispose() {
    _peerController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await widget.state.submitTransfer(
        peerId: _peerController.text,
        amount: _amountController.text,
        txType: _txType,
      );
      if (!mounted) return;
      _amountController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Movimentação enviada com sucesso.')),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 18),
      children: [
        InasxPanel(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const InasxSectionTitle(title: 'Nova movimentação'),
                const SizedBox(height: 6),
                Text(
                  'Transações manuais são registradas no extrato Inasx. '
                  'Compras do FreeMarket continuam no checkout.',
                  style: TextStyle(color: palette.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _peerController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'ID Inasx do destinatário',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Informe o identificador do destinatário.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Valor',
                    prefixIcon: Icon(Icons.toll_outlined),
                    suffixText: 'INX',
                  ),
                  validator: (value) {
                    final amount = double.tryParse((value ?? '').trim());
                    if (amount == null || !amount.isFinite || amount <= 0) {
                      return 'Informe um valor numérico maior que zero.';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _txType,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de movimentação',
                    prefixIcon: Icon(Icons.tune_rounded),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'transfer',
                      child: Text('Transferência'),
                    ),
                    DropdownMenuItem(value: 'burn', child: Text('Queima')),
                  ],
                  onChanged: _submitting
                      ? null
                      : (value) {
                          if (value != null) setState(() => _txType = value);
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
                        : const Icon(Icons.send_rounded),
                    label: Text(
                      _submitting ? 'Enviando…' : 'Confirmar movimentação',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        InasxPanel(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: palette.module),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Confira o destinatário e o valor antes de confirmar. '
                  'A operação é enviada ao serviço Inasx autenticado.',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
