import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../media/pixel_image.dart';
import '../models/obj_ah_item.dart';

class ObjTile extends StatelessWidget {
  const ObjTile({required this.item, required this.palette, super.key});

  final ObjAhItem item;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: const Color(0xFF111216),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: () => _openDetails(context),
        child: PixelImage(imagePixel: item.imagePixel),
      ),
    );
  }

  void _openDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox.square(
                  dimension: 152,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: PixelImage(imagePixel: item.imagePixel),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'obj.ah',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  label: 'idaction',
                  value: item.idaction,
                  palette: palette,
                ),
                _DetailRow(
                  label: 'typeobj',
                  value: item.typeobj,
                  palette: palette,
                ),
                _DetailRow(
                  label: 'value',
                  value: item.value.isEmpty ? '—' : item.value,
                  palette: palette,
                ),
                _DetailRow(
                  label: 'owner',
                  value: item.owner,
                  palette: palette,
                ),
                _DetailRow(
                  label: 'Criado em',
                  value: _formatDate(item.createdAt),
                  palette: palette,
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ActionButton(
                      label: 'Usar',
                      icon: Icons.play_arrow_rounded,
                      palette: palette,
                      onPressed: () => _showComingSoon(sheetContext),
                    ),
                    _ActionButton(
                      label: 'Transferir',
                      icon: Icons.send_rounded,
                      palette: palette,
                      onPressed: () => _showComingSoon(sheetContext),
                    ),
                    _ActionButton(
                      label: 'Queimar',
                      icon: Icons.local_fire_department_outlined,
                      palette: palette,
                      onPressed: () => _showComingSoon(sheetContext),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ação disponível em breve.')),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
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
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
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

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.palette,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final EnxosPalette palette;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: const Color(0xFF006B7F)),
      label: Text(
        label,
        style: TextStyle(color: palette.textPrimary, fontSize: 12),
      ),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: palette.border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }
}
