import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'auth_state.dart';
import 'enx_module.dart';
import 'enx_route.dart';
import 'enx_router.dart';
import 'enxos_shell.dart';
import 'enxos_theme.dart';
import 'enxos_watercolor_state.dart';
import 'foreground_service.dart';
import 'module_state.dart';
import 'news_api.dart';
import 'news_detail_screen.dart';

const kNewsEndpoint = 'https://tts.enxos.online/f/n1319.php';
const kEnxApiToken = '1123581321345589144233377';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final PageController _newsPageController;
  int _newsCurrentPage = 0;
  List<NewsItem> _newsPosts = [];
  Timer? _newsAutoAdvanceTimer;
  bool _newsLoading = true;
  String? _newsError;

  static const _newsAutoAdvanceInterval = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    _newsPageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNews());
  }

  /// AuthState.publicId + EnxosWatercolorState.watercolor (não existe watercolor no AuthState).
  NewsApi? _buildApi() {
    final auth = context.read<AuthState>();
    final watercolor = context.read<EnxosWatercolorState>();
    final watercolor = (watercolor.watercolor ?? '').trim();
    final idPub = (auth.publicId ?? watercolor.idPub ?? '').trim();
    if (watercolor.isEmpty) return null;
    return NewsApi(
      baseUrl: kNewsEndpoint,
      token: kEnxApiToken,
      watercolor: watercolor,
      idPub: idPub.isEmpty ? null : idPub,
    );
  }

  Future<void> _loadNews() async {
    if (!mounted) return;
    setState(() {
      _newsLoading = true;
      _newsError = null;
    });

    // Watercolor pode ainda não ter puxado o watercolor no 1º frame.
    NewsApi? api = _buildApi();
    if (api == null) {
      try {
        await context.read<EnxosWatercolorState>().refresh();
      } catch (_) {}
      if (!mounted) return;
      api = _buildApi();
    }

    if (api == null) {
      setState(() {
        _newsLoading = false;
        _newsError = 'Aguardando WATERCOLOR do watercolor… toque em atualizar';
        _newsPosts = [];
      });
      return;
    }

    try {
      final list = await api.listNews(limit: 20);
      if (!mounted) return;
      setState(() {
        _newsPosts = list;
        _newsLoading = false;
        _newsError = null;
        _newsCurrentPage = 0;
      });
      _startNewsAutoAdvance();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Bad state: ', '').replaceFirst('Exception: ', '');
      setState(() {
        _newsLoading = false;
        _newsError = msg.isEmpty ? 'Falha ao carregar #news' : msg;
        _newsPosts = [];
      });
    }
  }

  void _startNewsAutoAdvance() {
    _newsAutoAdvanceTimer?.cancel();
    if (_newsPosts.length <= 1) return;
    _newsAutoAdvanceTimer = Timer.periodic(_newsAutoAdvanceInterval, (_) {
      if (!mounted || !_newsPageController.hasClients) return;
      final next = (_newsCurrentPage + 1) % _newsPosts.length;
      _newsPageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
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

  void _openNews(NewsItem post) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NewsDetailScreen(
          post: post,
          api: _buildApi(),
          onLauncherTap: _handleLauncherTap,
          onSignOut: _signOut,
        ),
      ),
    );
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
          Row(
            children: [
              Text(
                '#news',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Atualizar',
                onPressed: _newsLoading ? null : _loadNews,
                icon: Icon(Icons.refresh, color: palette.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_newsLoading)
            const SizedBox(
              height: 280,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_newsPosts.isEmpty)
            SizedBox(
              height: 160,
              child: Center(
                child: Text(
                  _newsError ?? 'Nenhuma notícia #news ainda',
                  style: TextStyle(color: palette.textMuted),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 280,
              child: PageView.builder(
                controller: _newsPageController,
                onPageChanged: (index) {
                  setState(() => _newsCurrentPage = index);
                },
                itemCount: _newsPosts.length,
                itemBuilder: (context, index) {
                  final post = _newsPosts[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: _NewsCard(
                      post: post,
                      palette: palette,
                      onTap: () => _openNews(post),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _newsPosts.length,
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
          ],
          const SizedBox(height: 26),
          Container(
            height: 140,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Center(
              child: Text(
                'Espaço reservado para futuras ferramentas',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({
    required this.post,
    required this.palette,
    this.onTap,
  });

  final NewsItem post;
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
              SizedBox(
                height: 140,
                width: double.infinity,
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
                    if (post.verified >= 1)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Icon(
                          Icons.verified,
                          size: 18,
                          color: post.verified >= 2
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF5AB31E),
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
                      Text(
                        post.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Text(
                          post.body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13,
                            height: 1.4,
                          ),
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
    super.key,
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
      child: child ??
          Center(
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
                ],
              ),
            ),
          ),
    );
  }
}
