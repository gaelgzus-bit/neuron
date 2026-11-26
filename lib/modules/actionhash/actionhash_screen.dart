import 'package:flutter/material.dart';

import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enxos_theme.dart';

/// Tela principal do módulo ActionHash.
/// Bandeja inferior fixa em todas as abas internas:
/// Inventory · Exchange · Store · Menu
class ActionHashScreen extends StatefulWidget {
  const ActionHashScreen({required this.onLauncherTap, super.key});

  final EnxosLauncherCallback onLauncherTap;

  @override
  State<ActionHashScreen> createState() => _ActionHashScreenState();
}

class _ActionHashScreenState extends State<ActionHashScreen> {
  int _tab = 0; // 0 inventory, 1 exchange, 2 store, 3 menu

  /// Filtro de tipo no Inventory (null = todos).
  String? _typeFilter;

  // Mock local até ligar Dataniverse / cache.
  // typeobj: text | coin | badge | pop
  late final List<_ObjAhItem> _items = [
    _ObjAhItem(
      idaction: 'AH001',
      typeobj: 'coin',
      value: '100',
      owner: '935711775016',
      createdAt: DateTime.now(),
    ),
    _ObjAhItem(
      idaction: 'AH002',
      typeobj: 'badge',
      value: '1',
      owner: '935711775016',
      createdAt: DateTime.now(),
    ),
    _ObjAhItem(
      idaction: 'AH003',
      typeobj: 'text',
      value: '',
      owner: '935711775016',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    _ObjAhItem(
      idaction: 'AH004',
      typeobj: 'pop',
      value: '50',
      owner: '935711775016',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    _ObjAhItem(
      idaction: 'AH005',
      typeobj: 'coin',
      value: '25',
      owner: '935711775016',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];

  static const _brand = Color(0xFF006B7F);

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              title: 'ActionHash',
              onBack: () => widget.onLauncherTap(null),
              palette: palette,
            ),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  _InventoryView(
                    items: _items,
                    typeFilter: _typeFilter,
                    onTypeFilter: (t) => setState(() => _typeFilter = t),
                    palette: palette,
                  ),
                  _PlaceholderTab(
                    title: 'Exchange',
                    subtitle: 'Troca e transferência de obj.ah',
                    palette: palette,
                  ),
                  _PlaceholderTab(
                    title: 'Store',
                    subtitle: 'Aquisição e catálogo público',
                    palette: palette,
                  ),
                  _MenuTab(
                    palette: palette,
                    onLauncherTap: widget.onLauncherTap,
                  ),
                ],
              ),
            ),
            _FloatingTray(
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
              palette: palette,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.onBack,
    required this.palette,
  });

  final String title;
  final VoidCallback onBack;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.textPrimary),
          ),
          Text(
            title,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Inventory — grade por data + filtro por tipo
// ---------------------------------------------------------------------------
class _InventoryView extends StatelessWidget {
  const _InventoryView({
    required this.items,
    required this.typeFilter,
    required this.onTypeFilter,
    required this.palette,
  });

  final List<_ObjAhItem> items;
  final String? typeFilter;
  final ValueChanged<String?> onTypeFilter;
  final EnxosPalette palette;

  static const _types = ['coin', 'badge', 'text', 'pop'];

  @override
  Widget build(BuildContext context) {
    final filtered = typeFilter == null
        ? items
        : items.where((e) => e.typeobj == typeFilter).toList();

    final sections = _groupByDay(filtered);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _Chip(
                  label: 'Todos',
                  selected: typeFilter == null,
                  onTap: () => onTypeFilter(null),
                  palette: palette,
                ),
                ..._types.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _Chip(
                      label: t,
                      selected: typeFilter == t,
                      onTap: () => onTypeFilter(t),
                      palette: palette,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Nenhum obj.ah neste filtro',
                    style: TextStyle(color: palette.textMuted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 100),
                  itemCount: sections.length,
                  itemBuilder: (context, i) {
                    final section = sections[i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                          child: Text(
                            section.label,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                            childAspectRatio: 1,
                          ),
                          itemCount: section.items.length,
                          itemBuilder: (context, j) {
                            final item = section.items[j];
                            return _ObjTile(item: item, palette: palette);
                          },
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  List<_DaySection> _groupByDay(List<_ObjAhItem> list) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final map = <String, List<_ObjAhItem>>{};
    for (final item in list) {
      final d = DateTime(item.createdAt.year, item.createdAt.month, item.createdAt.day);
            final label = d == today
          ? 'Today'
          : d == yesterday
              ? 'Yesterday'
              : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      map.putIfAbsent(label, () => []).add(item);
    }
    // Ordem: Today, Yesterday, depois datas mais recentes
    final order = <String>[];
    if (map.containsKey('Today')) order.add('Today');
    if (map.containsKey('Yesterday')) order.add('Yesterday');
    final rest = map.keys.where((k) => k != 'Today' && k != 'Yesterday').toList()
      ..sort((a, b) => b.compareTo(a));
    order.addAll(rest);

    return order
        .map((k) => _DaySection(label: k, items: map[k]!))
        .toList();
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.palette,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF006B7F) : palette.border.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : palette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _ObjTile extends StatelessWidget {
  const _ObjTile({required this.item, required this.palette});

  final _ObjAhItem item;
  final EnxosPalette palette;

  IconData get _icon {
    switch (item.typeobj) {
      case 'coin':
        return Icons.monetization_on_outlined;
      case 'badge':
        return Icons.verified_outlined;
      case 'pop':
        return Icons.auto_awesome_outlined;
      default:
        return Icons.notes_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.modal,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          // detalhe / use / transfer / burn — próximo bloco
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_icon, color: const Color(0xFF006B7F), size: 22),
              const Spacer(),
              Text(
                item.typeobj,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              if (item.value.isNotEmpty)
                Text(
                  item.value,
                  style: TextStyle(color: palette.textMuted, fontSize: 11),
                ),
              Text(
                item.idaction,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 10,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Placeholders
// ---------------------------------------------------------------------------
class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({
    required this.title,
    required this.subtitle,
    required this.palette,
  });

  final String title;
  final String subtitle;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.construction_rounded, size: 40, color: palette.textMuted),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textMuted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTab extends StatelessWidget {
  const _MenuTab({
    required this.palette,
    required this.onLauncherTap,
  });

  final EnxosPalette palette;
  final EnxosLauncherCallback onLauncherTap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        ListTile(
          leading: Icon(Icons.home_outlined, color: palette.textPrimary),
          title: Text('Voltar ao enxOS', style: TextStyle(color: palette.textPrimary)),
          onTap: () => onLauncherTap(null),
        ),
        ListTile(
          leading: Icon(Icons.info_outline, color: palette.textPrimary),
          title: Text('Sobre ActionHash', style: TextStyle(color: palette.textPrimary)),
          subtitle: Text(
            'Inventário, troca e loja de obj.ah',
            style: TextStyle(color: palette.textMuted),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Bandeja flutuante fixa (estilo da referência)
// ---------------------------------------------------------------------------
class _FloatingTray extends StatelessWidget {
  const _FloatingTray({
    required this.index,
    required this.onChanged,
    required this.palette,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final EnxosPalette palette;

  static const _items = [
    (Icons.grid_view_rounded, 'Inventory'),
    (Icons.swap_horiz_rounded, 'Exchange'),
    (Icons.storefront_outlined, 'Store'),
    (Icons.menu_rounded, 'Menu'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Material(
        elevation: 8,
        color: palette.modal,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: List.generate(_items.length, (i) {
              final selected = index == i;
              final icon = _items[i].$1;
              final label = _items[i].$2;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onChanged(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 22,
                        color: selected
                            ? const Color(0xFF006B7F)
                            : palette.textMuted,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? const Color(0xFF006B7F)
                              : palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Modelos locais
// ---------------------------------------------------------------------------
class _ObjAhItem {
  _ObjAhItem({
    required this.idaction,
    required this.typeobj,
    required this.value,
    required this.owner,
    required this.createdAt,
  });

  final String idaction;
  final String typeobj;
  final String value;
  final String owner;
  final DateTime createdAt;
}

class _DaySection {
  _DaySection({required this.label, required this.items});

  final String label;
  final List<_ObjAhItem> items;
}