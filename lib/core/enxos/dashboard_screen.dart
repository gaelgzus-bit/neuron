import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'auth_state.dart';
import 'enx_module.dart';
import 'enx_route.dart';
import 'enx_router.dart';
import 'foreground_service.dart';
import 'enxos_shell.dart';
import 'enxos_theme.dart';
import 'module_state.dart';
import 'news_detail_screen.dart';

// Models
class NewsPost {
  final String id;
  final String imageUrl;
  final String author;
  final String quote;
  final DateTime timestamp;

  NewsPost({
    required this.id,
    required this.imageUrl,
    required this.author,
    required this.quote,
    required this.timestamp,
  });
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late PageController _newsPageController;
  int _newsCurrentPage = 0;
  late List<NewsPost> _mockNewsPosts;
  Timer? _newsAutoAdvanceTimer;

  static const _newsAutoAdvanceInterval = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    _newsPageController = PageController();
    _initMockData();
    _startNewsAutoAdvance();
  }

  void _startNewsAutoAdvance() {
    _newsAutoAdvanceTimer?.cancel();
    if (_mockNewsPosts.length <= 1) return;
    _newsAutoAdvanceTimer = Timer.periodic(_newsAutoAdvanceInterval, (_) {
      if (!mounted || !_newsPageController.hasClients) return;
      final next = (_newsCurrentPage + 1) % _mockNewsPosts.length;
      _newsPageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  void _initMockData() {
    _mockNewsPosts = [
      NewsPost(
        id: 'news_1',
        imageUrl: 'https://via.placeholder.com/400x250?text=News+1',
        author: 'Steve',
        quote: 'Arquitetura clara: shell compartilhado com módulos isolados',
        timestamp: DateTime.now().subtract(const Duration(minutes: 45)),
      ),
      NewsPost(
        id: 'news_2',
        imageUrl: 'https://via.placeholder.com/400x250?text=News+2',
        author: 'Alice',
        quote: 'Persistência local de tema + sincronização remota de cor',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      NewsPost(
        id: 'news_3',
        imageUrl: 'https://via.placeholder.com/400x250?text=News+3',
        author: 'Bob',
        quote: 'Serviço Android com notificação persistente',
        timestamp: DateTime.now().subtract(const Duration(hours: 5)),
      ),
    ];
  }

  @override
  void dispose() {
    _newsAutoAdvanceTimer?.cancel();
    _newsPageController.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    await ForegroundServiceController.stop();
    if (!mounted) return;
    context.read<EnxRouter>().clearActive();
    context.read<ModuleState>().clear();
    await context.read<AuthState>().signOut();
  }

  Future<void> _handleLauncherTap(EnxModule? module) async {
    if (module == null) {
      context.read<EnxRouter>().clearActive();
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    await context.read<EnxRouter>().open(EnxRoute(module: module));
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);

    return EnxosShell(
      onSignOut: _signOut,
      onLauncherTap: _handleLauncherTap,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 20),
        children: [
          // #news Carousel
          Text(
            '#news',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 280,
            child: PageView.builder(
              controller: _newsPageController,
              onPageChanged: (index) {
                setState(() => _newsCurrentPage = index);
              },
              itemCount: _mockNewsPosts.length,
              itemBuilder: (context, index) {
                final post = _mockNewsPosts[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _NewsCard(
                    post: post,
                    palette: palette,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NewsDetailScreen(post: post),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          // Indicadores
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _mockNewsPosts.length,
              (index) => Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: index == _newsCurrentPage
                      ? palette.module
                      : palette.textMuted.withValues(alpha: 0.3),
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),

          // Card Vazio Maciço para Futuras Ferramentas
          Container(
            height: 140,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.widgets_outlined,
                    color: palette.textMuted.withValues(alpha: 0.5),
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Espaço reservado para futuras ferramentas',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.post, required this.palette, this.onTap});

  final NewsPost post;
  final EnxosPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 140,
              width: double.infinity,
              color: palette.textMuted.withValues(alpha: 0.1),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    post.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.image_not_supported_outlined,
                      color: palette.textMuted,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5AB31E),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        '#news',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: palette.module.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.person_outline,
                            color: palette.module,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          post.author,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Text(
                        post.quote,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 13,
                          height: 1.4,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class ModuleHomeScreen extends StatelessWidget {
  const ModuleHomeScreen({
    required this.module,
    this.onLauncherTap,
    this.child,
    super.key
  });

  final EnxModule module;
  final EnxosLauncherCallback? onLauncherTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    return EnxosShell(
      module: module,
      onLauncherTap: onLauncherTap,
      extraActionLabel: 'Bloquear módulo',
      extraActionIcon: Icons.lock_outline,
      onExtraAction: () {
        context.read<ModuleState>().lock(module);
        Navigator.of(context).pop();
      },
      child: child ?? Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 50,
                color: palette.module,
              ),
              const SizedBox(height: 18),
              Text(
                '${module.title} desbloqueado',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Sessão isolada • ${module.id}',
                style: TextStyle(color: palette.textSecondary),
              ),
              const SizedBox(height: 18),
              Text(
                '',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textMuted, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
