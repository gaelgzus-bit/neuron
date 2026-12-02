import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/enxos/enx_module.dart';
import '../../../core/enxos/enx_route.dart';
import '../../../core/enxos/enx_router.dart';
import '../../../core/enxos/enxos_theme.dart';
import '../media/pixel_image.dart';
import '../models/obj_ah_item.dart';

class StoreView extends StatelessWidget {
  const StoreView({
    required this.items,
    required this.palette,
    this.onRefresh,
    super.key,
  });

  final List<ObjAhItem> items;
  final EnxosPalette palette;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final listedItems = items;

    final grid = listedItems.isEmpty
        ? ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: 220,
                child: Center(
                  child: Text(
                    'Nada à venda',
                    style: TextStyle(color: palette.textMuted),
                  ),
                ),
              ),
            ],
          )
        : GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: listedItems.length,
            itemBuilder: (context, index) => _StorePixelTile(
              item: listedItems[index],
              palette: palette,
              onTap: () => _showDetails(context, listedItems[index]),
            ),
          );

    final refresh = onRefresh;
    return refresh == null
        ? grid
        : RefreshIndicator(onRefresh: refresh, child: grid);
  }

  void _showDetails(BuildContext context, ObjAhItem item) {
    final router = context.read<EnxRouter>();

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
                  'obj.ah à venda',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _StoreDetailRow(
                  label: 'idaction',
                  value: item.idaction,
                  palette: palette,
                ),
                _StoreDetailRow(
                  label: 'typeobj',
                  value: item.typeobj,
                  palette: palette,
                ),
                _StoreDetailRow(
                  label: 'Vendedor',
                  value: item.owner,
                  palette: palette,
                ),
                _StoreDetailRow(
                  label: 'Preço',
                  value: item.salePrice,
                  palette: palette,
                ),
                if (item.planted != null && item.planted!.isNotEmpty)
                  _StoreDetailRow(
                    label: 'Planted',
                    value: item.planted!,
                    palette: palette,
                  ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => unawaited(
                      router.open(
                        EnxRoute(
                          module: EnxModule.freeMarket,
                          action: 'checkout',
                          params: {
                            'idaction': item.idaction,
                            'price': item.salePrice,
                            'seller': item.owner,
                            'planted': item.planted ?? '',
                            'return': 'actionHash',
                          },
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.shopping_cart_outlined),
                    label: const Text('Comprar'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF006B7F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StorePixelTile extends StatelessWidget {
  const _StorePixelTile({
    required this.item,
    required this.palette,
    required this.onTap,
  });

  final ObjAhItem item;
  final EnxosPalette palette;
  final VoidCallback onTap;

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
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PixelImage(imagePixel: item.imagePixel),
            Positioned(
              left: 7,
              top: 7,
              right: 7,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    item.idaction,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 7,
              bottom: 7,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    item.salePrice,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreDetailRow extends StatelessWidget {
  const _StoreDetailRow({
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
              style: TextStyle(color: palette.textMuted, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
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
