import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../models/inasx_models.dart';
import '../state/inasx_state.dart';
import 'inasx_shared.dart';

class InasxDashboardScreen extends StatelessWidget {
  const InasxDashboardScreen({
    required this.state,
    required this.onRefresh,
    required this.onTransferTap,
    super.key,
  });

  final InasxState state;
  final Future<void> Function() onRefresh;
  final VoidCallback onTransferTap;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final profile = state.profile;
    final metrics = state.metrics;

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: palette.module,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 16),
        children: [
          _BalanceCard(
            balance: profile?.inx,
            idInasx: profile?.idInasx ?? state.idInasx,
            onTransferTap: onTransferTap,
            palette: palette,
          ),
          const SizedBox(height: 16),
          InasxSectionTitle(title: 'Panorama da rede'),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _MetricCard(
                    width: cardWidth,
                    label: 'Oferta total',
                    value: metrics?.supply ?? '—',
                    icon: Icons.pie_chart_outline_rounded,
                    palette: palette,
                  ),
                  _MetricCard(
                    width: cardWidth,
                    label: 'Movimentado',
                    value: metrics?.moved ?? '—',
                    icon: Icons.swap_horiz_rounded,
                    palette: palette,
                  ),
                  _MetricCard(
                    width: cardWidth,
                    label: 'Queimado',
                    value: metrics?.burned ?? '—',
                    icon: Icons.local_fire_department_outlined,
                    palette: palette,
                  ),
                  _MetricCard(
                    width: cardWidth,
                    label: 'Emissão proof',
                    value: metrics?.emittedProof ?? '—',
                    icon: Icons.verified_outlined,
                    palette: palette,
                  ),
                  _MetricCard(
                    width: cardWidth,
                    label: 'Emissão reserve',
                    value: metrics?.emittedReserve ?? '—',
                    icon: Icons.savings_outlined,
                    palette: palette,
                  ),
                  _MetricCard(
                    width: cardWidth,
                    label: 'Limite de emissão',
                    value: metrics?.capUnits ?? '—',
                    icon: Icons.stacked_bar_chart_rounded,
                    palette: palette,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          InasxPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const InasxSectionTitle(title: 'Dados da conta'),
                const SizedBox(height: 8),
                InasxInfoLine(
                  label: 'ID público',
                  value: profile?.idPub ?? '—',
                ),
                InasxInfoLine(
                  label: 'Stamp / flags',
                  value: profile == null
                      ? '—'
                      : '${profile.stamp} / ${profile.flags}',
                ),
                if (profile?.keywords?.isNotEmpty == true)
                  InasxInfoLine(
                    label: 'Keywords',
                    value: profile!.keywords!,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          InasxPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InasxSectionTitle(
                  title: 'Atividade recente',
                  trailing: Text(
                    '${state.extEntries.length}',
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (state.extEntries.isEmpty)
                  const InasxEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Nenhuma movimentação ainda',
                  )
                else
                  ...state.extEntries.take(3).map(
                    (entry) => _RecentActivity(entry: entry, state: state),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balance,
    required this.idInasx,
    required this.onTransferTap,
    required this.palette,
  });

  final double? balance;
  final String idInasx;
  final VoidCallback onTransferTap;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            palette.module,
            Color.lerp(palette.module, Colors.black, 0.22)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: palette.module.withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white70,
                size: 19,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'SALDO INASX',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                Icons.circle,
                size: 8,
                color: balance == null ? Colors.orangeAccent : Colors.greenAccent,
              ),
              const SizedBox(width: 5),
              Text(
                balance == null ? 'Carregando' : 'Ativo',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            balance == null ? '— INX' : '${balance!.toStringAsFixed(8)} INX',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            idInasx.isEmpty ? 'Identificador indisponível' : 'ID  $idInasx',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: onTransferTap,
              icon: const Icon(Icons.arrow_outward_rounded, size: 17),
              label: const Text('Transferir'),
              style: FilledButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.17),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.palette,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: InasxPanel(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: palette.module, size: 20),
            const SizedBox(height: 12),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(color: palette.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentActivity extends StatelessWidget {
  const _RecentActivity({required this.entry, required this.state});

  final InasxExtEntry entry;
  final InasxState state;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final outgoing = entry.ownerId == state.idInasx;
    final amountColor = outgoing ? palette.textBody : const Color(0xFF21865B);
    final sign = outgoing ? '−' : '+';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: palette.module.withValues(alpha: 0.1),
        child: Icon(
          outgoing ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          color: palette.module,
          size: 19,
        ),
      ),
      title: Text(
        outgoing ? 'Enviado · ${entry.txType}' : 'Recebido · ${entry.txType}',
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        outgoing ? 'Para ${entry.peerId}' : 'De ${entry.ownerId}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.textMuted, fontSize: 11),
      ),
      trailing: Text(
        '$sign${entry.amount.toStringAsFixed(6)}',
        style: TextStyle(
          color: amountColor,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
