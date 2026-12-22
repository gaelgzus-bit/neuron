import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/inasx_models.dart';
import '../state/inasx_state.dart';
import 'inasx_shared.dart';

class InasxStatementScreen extends StatelessWidget {
  const InasxStatementScreen({
    required this.state,
    required this.onRefresh,
    super.key,
  });

  final InasxState state;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final entries = state.extEntries;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: palette.module,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 18),
        children: [
          InasxPanel(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InasxSectionTitle(
                  title: 'Todas as movimentações',
                  trailing: Text(
                    '${entries.length}',
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (entries.isEmpty)
                  const InasxEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Seu extrato está vazio',
                    message: 'As movimentações aparecerão aqui.',
                  )
                else
                  ...entries.map(
                    (entry) => _StatementEntry(
                      entry: entry,
                      idInasx: state.idInasx,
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

class _StatementEntry extends StatelessWidget {
  const _StatementEntry({
    required this.entry,
    required this.idInasx,
  });

  final InasxExtEntry entry;
  final String idInasx;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final outgoing = entry.ownerId == idInasx;
    final incoming = entry.peerId == idInasx && !outgoing;
    final sign = outgoing ? '−' : incoming ? '+' : '';
    final counterparty = outgoing
        ? 'Para ${entry.peerId}'
        : incoming
        ? 'De ${entry.ownerId}'
        : 'ID ${entry.peerId}';
    final date = entry.createdAt ??
        DateTime.fromMillisecondsSinceEpoch(entry.timestamp * 1000);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: palette.module.withValues(alpha: 0.1),
            child: Icon(
              entry.txType == 'burn'
                  ? Icons.local_fire_department_outlined
                  : outgoing
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              color: palette.module,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.txType == 'burn'
                      ? 'Queima de INX'
                      : outgoing
                      ? 'Transferência enviada'
                      : incoming
                      ? 'Transferência recebida'
                      : 'Movimentação INX',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$counterparty · ${_formatDate(date)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$sign${entry.amount.toStringAsFixed(6)}',
            style: TextStyle(
              color: incoming ? const Color(0xFF21865B) : palette.textBody,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} às $hour:$minute';
  }
}
