import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/enxos/enxos_theme.dart';
import '../../../modules/actionhash/media/pixel_image.dart';
import '../models/pigeon_models.dart';
import '../services/pigeon_image_picker.dart';
import '../widgets/pigeon_avatar.dart';
import '../widgets/verified_badge.dart';

class FeedTab extends StatefulWidget {
  const FeedTab({
    required this.posts,
    required this.currentUser,
    required this.primary,
    required this.palette,
    required this.onCreatePost,
    required this.onLikePost,
    required this.onContactAuthor,
    required this.onProfileAuthor,
    required this.onEditPost,
    required this.onDeletePost,
    required this.onReportPost,
    required this.onGiftPost,
    this.scrollToPostId,
    this.scrollToPostKey,
    super.key,
  });

  final List<PigeonFeedPost> posts;
  final PigeonProfile currentUser;
  final Color primary;
  final EnxosPalette palette;
  final Future<void> Function(String content, String? imageDataUri)
  onCreatePost;
  final Future<void> Function(PigeonFeedPost post) onLikePost;
  final ValueChanged<PigeonProfile> onContactAuthor;
  final ValueChanged<PigeonProfile> onProfileAuthor;
  final Future<void> Function(PigeonFeedPost post, String content) onEditPost;
  final Future<void> Function(PigeonFeedPost post) onDeletePost;
  final Future<void> Function(PigeonFeedPost post, String reason) onReportPost;
  final Future<void> Function(PigeonFeedPost post) onGiftPost;
  final int? scrollToPostId;
  final GlobalKey? scrollToPostKey;

  @override
  State<FeedTab> createState() => _FeedTabState();
}

class _FeedTabState extends State<FeedTab> {
  Future<void> _composePost() async {
    final controller = TextEditingController();
    final post = await showDialog<({String content, String? imageDataUri})>(
      context: context,
      builder: (dialogContext) {
        String? imageDataUri;
        Uint8List? imageBytes;
        String? imageError;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: widget.palette.modal,
            title: Text(
              'Criar publicação',
              style: TextStyle(color: widget.palette.textPrimary),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    autofocus: true,
                    maxLines: 4,
                    maxLength: 1000,
                    style: TextStyle(color: widget.palette.textPrimary),
                    decoration: const InputDecoration(
                      hintText: 'Em que estás a pensar?',
                      alignLabelWithHint: true,
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  if (imageBytes != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        imageBytes!,
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                  if (imageError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        imageError!,
                        style: const TextStyle(color: Color(0xFFEF4444)),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () async {
                      try {
                        final image = await pickPigeonImage();
                        if (image != null) {
                          setDialogState(() {
                            imageBytes = image.bytes;
                            imageDataUri = image.dataUri;
                            imageError = null;
                          });
                        }
                      } on PigeonImageException catch (error) {
                        setDialogState(() => imageError = error.message);
                      } catch (_) {
                        setDialogState(
                          () =>
                              imageError = 'Não foi possível abrir a galeria.',
                        );
                      }
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      imageBytes == null ? 'Adicionar imagem' : 'Trocar imagem',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: controller.text.trim().isEmpty &&
                        imageDataUri == null
                    ? null
                    : () => Navigator.pop(dialogContext, (
                        content: controller.text.trim(),
                        imageDataUri: imageDataUri,
                      )),
                child: const Text('Publicar'),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
    if (post != null) {
      try {
        await widget.onCreatePost(post.content, post.imageDataUri);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Não foi possível publicar: $error')),
          );
        }
      }
    }
  }

  Future<void> _toggleLike(PigeonFeedPost post) async {
    if (post.postId == null) return;
    try {
      await widget.onLikePost(post);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível curtir: $error')),
        );
      }
    }
  }

  Future<void> _giftPost(PigeonFeedPost post) async {
    if (post.postId == null) return;
    try {
      await widget.onGiftPost(post);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível presentear: $error')),
        );
      }
    }
  }

  Future<void> _editPost(PigeonFeedPost post) async {
    final controller = TextEditingController(text: post.content);
    final content = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.palette.modal,
        title: Text(
          'Editar publicação',
          style: TextStyle(color: widget.palette.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(alignLabelWithHint: true),
          style: TextStyle(color: widget.palette.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (content == null || content.trim().isEmpty) return;
    await _runPostAction(
      'Não foi possível editar a publicação',
      () => widget.onEditPost(post, content.trim()),
    );
  }

  Future<void> _deletePost(PigeonFeedPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.palette.modal,
        title: Text(
          'Apagar publicação?',
          style: TextStyle(color: widget.palette.textPrimary),
        ),
        content: Text(
          'A publicação será removida do feed.',
          style: TextStyle(color: widget.palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _runPostAction(
      'Não foi possível apagar a publicação',
      () => widget.onDeletePost(post),
    );
  }

  Future<void> _reportPost(PigeonFeedPost post) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.palette.modal,
        title: Text(
          'Denunciar publicação',
          style: TextStyle(color: widget.palette.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Motivo'),
          style: TextStyle(color: widget.palette.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Enviar denúncia'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.trim().isEmpty) return;
    await _runPostAction(
      'Não foi possível denunciar a publicação',
      () => widget.onReportPost(post, reason.trim()),
    );
  }

  Future<void> _runPostAction(
    String errorPrefix,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$errorPrefix: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 72),
      children: [
        _Composer(
          currentUser: widget.currentUser,
          primary: widget.primary,
          palette: widget.palette,
          onTap: _composePost,
        ),
        const SizedBox(height: 6),
        for (final post in widget.posts)
          _PostCard(
            key: post.postId == widget.scrollToPostId
                ? widget.scrollToPostKey
                : null,
            post: post,
            primary: widget.primary,
            palette: widget.palette,
            onLike: () => _toggleLike(post),
            onContactAuthor: () => widget.onContactAuthor(post.author),
            onProfileAuthor: () => widget.onProfileAuthor(post.author),
            onGift: () => _giftPost(post),
            isMine: post.author.id == widget.currentUser.id,
            onEdit: () => _editPost(post),
            onDelete: () => _deletePost(post),
            onReport: () => _reportPost(post),
          ),
        if (widget.posts.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Ainda não há publicações.',
                style: TextStyle(
                  color: widget.palette.textSecondary,
                  fontSize: 13,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.currentUser,
    required this.primary,
    required this.palette,
    required this.onTap,
  });

  final PigeonProfile currentUser;
  final Color primary;
  final EnxosPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          PigeonAvatar(
            profile: currentUser,
            primary: primary,
            palette: palette,
            radius: 17,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: palette.input,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    'Pensando em?',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.post,
    required this.primary,
    required this.palette,
    required this.onLike,
    required this.onContactAuthor,
    required this.onProfileAuthor,
    required this.onGift,
    required this.isMine,
    required this.onEdit,
    required this.onDelete,
    required this.onReport,
    super.key,
  });

  final PigeonFeedPost post;
  final Color primary;
  final EnxosPalette palette;
  final VoidCallback onLike;
  final VoidCallback onContactAuthor;
  final VoidCallback onProfileAuthor;
  final VoidCallback onGift;
  final bool isMine;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final imageUrl = post.imageUrl;
    final gifts = post.gifts
        .where((gift) => gift.imagePixel.trim().isNotEmpty)
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: onProfileAuthor,
                child: PigeonAvatar(
                  profile: post.author,
                  primary: primary,
                  palette: palette,
                  radius: 15,
                  useVerificationFallback: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            post.author.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        VerifiedBadge(verification: post.author.verification),
                      ],
                    ),
                    Text(
                      post.timeLabel,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              // Presentes no mesmo nível do menu (cabeçalho)
              if (gifts.isNotEmpty) ...[
                const SizedBox(width: 8),
                _GiftSlideshow(gifts: gifts, palette: palette),
              ],
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_horiz,
                  color: palette.textMuted,
                  size: 18,
                ),
                onSelected: (action) {
                  switch (action) {
                    case 'edit':
                      onEdit();
                      break;
                    case 'delete':
                      onDelete();
                      break;
                    case 'report':
                      onReport();
                      break;
                  }
                },
                itemBuilder: (_) => isMine
                    ? const [
                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Apagar')),
                      ]
                    : const [
                        PopupMenuItem(
                          value: 'report',
                          child: Text('Denunciar'),
                        ),
                      ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            post.content,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          if (imageUrl != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.network(
                imageUrl,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Divider(height: 1, color: palette.border),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onLike,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          post.isLiked
                              ? Icons.favorite
                              : Icons.favorite_border,
                          size: 15,
                          color: post.isLiked
                              ? const Color(0xFFF5B041)
                              : palette.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${post.likes}',
                          style: TextStyle(
                            color: post.isLiked
                                ? const Color(0xFFF5B041)
                                : palette.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(width: 1, height: 16, color: palette.border),
              Expanded(
                child: InkWell(
                  onTap: onContactAuthor,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 14.5,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Conversar',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(width: 1, height: 16, color: palette.border),
              Expanded(
                child: InkWell(
                  onTap: onGift,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.card_giftcard_outlined,
                          size: 15,
                          color: post.giftCount > 0
                              ? primary
                              : palette.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          post.giftCount > 0 ? '${post.giftCount}' : 'Presente',
                          style: TextStyle(
                            color: post.giftCount > 0
                                ? primary
                                : palette.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Card 48×48 no cabeçalho. Slideshow 3s.
/// Usa o mesmo [PixelImage] do ActionHash (`P{n}|palette|indices`).
class _GiftSlideshow extends StatefulWidget {
  const _GiftSlideshow({required this.gifts, required this.palette});

  final List<PigeonPostGift> gifts;
  final EnxosPalette palette;

  @override
  State<_GiftSlideshow> createState() => _GiftSlideshowState();
}

class _GiftSlideshowState extends State<_GiftSlideshow> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(covariant _GiftSlideshow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gifts.length != widget.gifts.length) {
      _index = 0;
      _arm();
    }
  }

  void _arm() {
    _timer?.cancel();
    if (widget.gifts.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.gifts.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.gifts.isEmpty) return const SizedBox.shrink();
    final safe = _index % widget.gifts.length;
    final code = widget.gifts[safe].imagePixel.trim();

    return SizedBox(
      width: 48,
      height: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.palette.input,
          border: Border.all(color: widget.palette.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: KeyedSubtree(
              key: ValueKey('$safe:$code'),
              child: code.isEmpty
                  ? Icon(
                      Icons.card_giftcard_rounded,
                      size: 20,
                      color: widget.palette.textMuted,
                    )
                  : PixelImage(imagePixel: code),
            ),
          ),
        ),
      ),
    );
  }
}
