import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/enxos/enxos_theme.dart';
import 'models/pigeon_models.dart';
import 'services/pigeon_audio_platform.dart';
import 'services/pigeon_image_picker.dart';
import 'widgets/pigeon_avatar.dart';
import 'widgets/verified_badge.dart';

class ChatDetailView extends StatefulWidget {
  const ChatDetailView({
    required this.conversation,
    required this.primary,
    required this.palette,
    required this.onBack,
    required this.onProfileTap,
    required this.onSendMessage,
    required this.onSendImage,
    required this.onSendPtt,
    required this.onRenameContact,
    required this.onDeleteConversation,
    super.key,
  });

  final PigeonConversation conversation;
  final Color primary;
  final EnxosPalette palette;
  final VoidCallback onBack;
  final ValueChanged<PigeonProfile> onProfileTap;
  final Future<void> Function(String body) onSendMessage;
  final Future<void> Function(String imageDataUri) onSendImage;
  final Future<void> Function(String filePath) onSendPtt;
  final Future<void> Function(String name) onRenameContact;
  final Future<void> Function() onDeleteConversation;

  @override
  State<ChatDetailView> createState() => _ChatDetailViewState();
}

class _ChatDetailViewState extends State<ChatDetailView> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  bool _recording = false;
  bool _startingRecording = false;
  bool _stopAfterStart = false;
  int _lastRenderedMessageCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLatest());
  }

  void _scrollToLatest() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
  }

  Future<void> _pickAndSendImage() async {
    try {
      final image = await pickPigeonImage();
      if (image == null || !mounted) return;
      await widget.onSendImage(image.dataUri);
      if (mounted) _scrollToLatest();
    } on PigeonImageException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar a imagem: $error')),
        );
      }
    }
  }

  Future<void> _startPtt() async {
    if (_sending || _startingRecording || _recording) return;
    _startingRecording = true;
    _stopAfterStart = false;
    try {
      await PigeonAudioPlatform.startRecording();
      _startingRecording = false;
      _recording = true;
      if (!mounted || _stopAfterStart) {
        await _finishPtt();
        return;
      }
      setState(() {});
    } catch (error) {
      _startingRecording = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível iniciar o PTT: $error')),
        );
      }
    }
  }

  Future<void> _stopPtt() async {
    if (_startingRecording) {
      _stopAfterStart = true;
      return;
    }
    if (!_recording) return;
    await _finishPtt();
  }

  Future<void> _finishPtt() async {
    if (!_recording) return;
    _recording = false;
    try {
      final path = await PigeonAudioPlatform.stopRecording();
      await widget.onSendPtt(path);
      await File(path).delete().catchError((_) => File(path));
      if (mounted) _scrollToLatest();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar o PTT: $error')),
        );
      }
    } finally {
      if (mounted) setState(() {});
    }
  }

  Color get _chatBackground => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF0B141A)
      : const Color(0xFFEFEAE2);

  Color get _sentBubble => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF005C4B)
      : const Color(0xFFD9FDD3);

  Color get _receivedBubble => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF202C33)
      : Colors.white;

  Future<void> _sendMessage() async {
    final body = _messageController.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.onSendMessage(body);
      if (!mounted) return;
      _messageController.clear();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _renameContact() async {
    final controller = TextEditingController(
      text: widget.conversation.profile.name,
    );
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.palette.modal,
        title: Text(
          'Renomear contato',
          style: TextStyle(color: widget.palette.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Nome do contato'),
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
    if (name == null || name.trim().isEmpty) return;
    try {
      await widget.onRenameContact(name.trim());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível renomear: $error')),
        );
      }
    }
  }

  Future<void> _confirmDeleteConversation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: widget.palette.modal,
        title: Text(
          'Apagar conversa?',
          style: TextStyle(color: widget.palette.textPrimary),
        ),
        content: Text(
          'O histórico de mensagens com este contato será removido.',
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
    try {
      await widget.onDeleteConversation();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível apagar: $error')),
        );
      }
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.conversation.profile;
    final messageCount = widget.conversation.messages.length;
    if (messageCount != _lastRenderedMessageCount) {
      _lastRenderedMessageCount = messageCount;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLatest());
    }
    return Column(
      children: [
        // Cabeçalho ajustado com menor padding vertical para reduzir a altura
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: widget.palette.card,
            border: Border(
              bottom: BorderSide(color: widget.palette.border, width: 1),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
                tooltip: 'Voltar',
                onPressed: widget.onBack,
                icon: Icon(Icons.arrow_back, color: widget.primary, size: 20),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () => widget.onProfileTap(profile),
                child: PigeonAvatar(
                  profile: profile,
                  primary: widget.primary,
                  palette: widget.palette,
                  radius: 14,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () => widget.onProfileTap(profile),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: widget.palette.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          VerifiedBadge(verification: profile.verification),
                        ],
                      ),
                      Text(
                        profile.isOnline ? 'Online' : profile.id,
                        style: TextStyle(
                          color: widget.palette.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.more_vert,
                  color: widget.palette.textSecondary,
                  size: 20,
                ),
                onSelected: (value) {
                  if (value == 'delete') {
                    _confirmDeleteConversation();
                  } else if (value == 'rename') {
                    _renameContact();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'rename',
                    child: Text('Renomear contato'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Apagar conversa'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: _chatBackground,
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              itemCount: widget.conversation.messages.length,
              itemBuilder: (context, index) {
                final message = widget.conversation.messages[index];
                return _MessageBubble(
                  message: message,
                  sentColor: _sentBubble,
                  receivedColor: _receivedBubble,
                  palette: widget.palette,
                );
              },
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: widget.palette.input,
            border: Border(
              top: BorderSide(color: widget.palette.border, width: 1),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  maxLines: 4,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  style: TextStyle(
                    color: widget.palette.textPrimary,
                    fontSize: 13.5,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Mensagem...',
                    hintStyle: TextStyle(color: widget.palette.textMuted),
                    filled: true,
                    fillColor: widget.palette.card,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: widget.primary.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Enviar imagem',
                visualDensity: VisualDensity.compact,
                onPressed: _sending ? null : _pickAndSendImage,
                icon: Icon(
                  Icons.image_outlined,
                  color: widget.palette.textSecondary,
                ),
              ),
              GestureDetector(
                onLongPressStart: (_) => _startPtt(),
                onLongPressEnd: (_) => _stopPtt(),
                onLongPressCancel: _stopPtt,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    _recording ? Icons.mic : Icons.mic_none,
                    color: _recording ? Colors.red : widget.palette.textSecondary,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: widget.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _sending ? null : _sendMessage,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.send, color: Colors.white, size: 16),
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

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.sentColor,
    required this.receivedColor,
    required this.palette,
  });

  final PigeonChatMessage message;
  final Color sentColor;
  final Color receivedColor;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 4),
        decoration: BoxDecoration(
          color: isMine ? sentColor : receivedColor,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(isMine ? 8 : 0),
            topRight: Radius.circular(isMine ? 0 : 8),
            bottomLeft: const Radius.circular(8),
            bottomRight: const Radius.circular(8),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x10000000),
              blurRadius: 1,
              offset: Offset(0, 1),
            ),
          ],
        ),
        // Utiliza Wrap ou Column com MainAxisSize.min para o balão ajustar rigorosamente ao texto
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.type == PigeonMessageType.image &&
                message.mediaUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.network(
                  message.mediaUrl!,
                  width: 220,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    width: 180,
                    height: 100,
                    child: Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
              )
            else if (message.type == PigeonMessageType.ptt)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                    padding: EdgeInsets.zero,
                    onPressed: message.mediaUrl == null
                        ? null
                        : () => PigeonAudioPlatform.play(message.mediaUrl!),
                    icon: Icon(
                      Icons.play_circle_fill,
                      color: palette.textPrimary,
                      size: 26,
                    ),
                  ),
                  Text(
                    'PTT enviado',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              )
            else
              Text(
                message.body,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 12.5,
                  height: 1.3,
                ),
              ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.timeLabel,
                  style: TextStyle(color: palette.textSecondary, fontSize: 9),
                ),
                if (isMine) ...[
                  const SizedBox(width: 3),
                  Icon(
                    Icons.done_all,
                    size: 12,
                    color: message.isRead ? Colors.blue : palette.textSecondary,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}