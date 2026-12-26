import 'package:flutter/material.dart';

import 'enxos_theme.dart';
import 'news_api.dart';

/// Detalhe de uma #news.
///
/// NÃO usa EnxosShell de novo — a rota já roda dentro do shell do app.
/// Aninhar outro shell recria cabeçalho/bandeja/módulos e parece tudo
/// "bloqueado" até o pop.
class NewsDetailScreen extends StatefulWidget {
  const NewsDetailScreen({
    required this.post,
    this.api,
    super.key,
  });

  final NewsItem post;
  final NewsApi? api;

  @override
  State<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends State<NewsDetailScreen> {
  String? _claimMsg;
  bool _loadingClaim = false;

  @override
  void initState() {
    super.initState();
    _tryClaim();
  }

  Future<void> _tryClaim() async {
    final api = widget.api;
    final planted = widget.post.planted;
    if (api == null || planted == null || planted.isEmpty) return;
    if (widget.post.claimed) {
      setState(() => _claimMsg = 'Badge já resgatado');
      return;
    }
    setState(() => _loadingClaim = true);
    try {
      final res = await api.openNews(widget.post.id);
      if (!mounted) return;
      setState(() {
        if (res.badgeQueued) {
          _claimMsg = 'Badge enfileirado · planted $planted';
        } else if (res.already) {
          _claimMsg = 'Badge já resgatado';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _claimMsg = 'Não foi possível resgatar badge');
      }
    } finally {
      if (mounted) setState(() => _loadingClaim = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final post = widget.post;

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back, color: palette.textPrimary),
                      tooltip: 'Voltar',
                    ),
                    const SizedBox(width: 4),
                    Container(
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
                    if (post.verified >= 1) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.verified,
                        size: 16,
                        color: post.verified >= 2
                            ? const Color(0xFF38BDF8)
                            : const Color(0xFF5AB31E),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
                    child: Container(
                      color: palette.textMuted.withValues(alpha: 0.1),
                      child: post.imageUrl.isEmpty
                          ? Icon(
                              Icons.image_not_supported_outlined,
                              color: palette.textMuted,
                            )
                          : Image.network(
                              post.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.image_not_supported_outlined,
                                color: palette.textMuted,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: palette.module.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.person_outline,
                        color: palette.module,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post.author.isEmpty ? 'Autor' : post.author,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            _timeAgo(post.timestamp),
                            style: TextStyle(
                              color: palette.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  post.body,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_loadingClaim) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(minHeight: 2),
                ],
                if (_claimMsg != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _claimMsg!,
                    style: TextStyle(
                      color: palette.module,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _timeAgo(DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'há ${diff.inHours} h';
    return 'há ${diff.inDays} d';
  }
}
