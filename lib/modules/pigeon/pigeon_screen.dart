import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/enxos/auth_state.dart';
import '../../core/enxos/enx_module.dart';
import '../../core/enxos/enx_route.dart';
import '../../core/enxos/enx_router.dart';
import '../../core/enxos/foreground_service.dart';
import '../../core/enxos/enxos_shell.dart';
import '../../core/enxos/enxos_theme.dart';
import '../../core/enxos/module_state.dart';
import '../actionhash/provider/actionhash_repository.dart';
import '../actionhash/media/pixel_image.dart';
import '../actionhash/models/obj_ah_item.dart';
import 'chat_detail_view.dart';
import 'dialogs/pigeon_add_contact_dialog.dart';
import 'models/pigeon_models.dart';
import 'profile/pigeon_contact_profile_sheet.dart';
import 'profile/pigeon_profile_screen.dart';
import 'services/pigeon_api.dart';
import 'services/pigeon_notification_sound.dart';
import 'services/pigeon_profile_preferences.dart';
import 'tabs/contacts_tab.dart';
import 'tabs/feed_tab.dart';
import 'tabs/messages_tab.dart';
import 'tabs/ptt_tab.dart';
import 'widgets/pigeon_avatar.dart';
import 'widgets/pigeon_fab.dart';
import 'widgets/pigeon_search_bar.dart';
import 'widgets/pigeon_tab_bar.dart';

/// Controlador das abas e das operações remotas do Pigeon com suporte global ao PTT.
class PigeonScreen extends StatefulWidget {
  const PigeonScreen({required this.onLauncherTap, super.key});

  final EnxosLauncherCallback onLauncherTap;

  @override
  State<PigeonScreen> createState() => _PigeonScreenState();
}

class _PigeonScreenState extends State<PigeonScreen>
    with SingleTickerProviderStateMixin {
  static const _primary = Color(0xFF5AB31E);

  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final List<PigeonConversation> _conversations = [];
  final List<PigeonProfile> _contacts = [];
  final List<PigeonFeedPost> _posts = [];

  PigeonApi? _api;
  EnxRouter? _router;
  PigeonProfile? _currentUser;
  PigeonConversation? _activeChat;
  Timer? _refreshTimer;
  int _tabIndex = 0;
  String _searchQuery = '';
  String? _loadError;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _hasLoadedData = false;
  bool _notificationSoundEnabled = true;
  bool _foregroundServiceRunning = false;
  bool _foregroundServiceBusy = false;
  PigeonFeedScope _feedScope = PigeonFeedScope.contacts;
  bool _showBadges = true;

  @override
  void initState() {
    super.initState();
    ForegroundServiceController.running.addListener(
      _handleForegroundServiceState,
    );
    _tabController = TabController(length: 4, vsync: this)
      ..addListener(_handleTabChange);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _router = context.read<EnxRouter>()..addListener(_onGiftReturn);
      await _refreshForegroundService();
      await _initialize();
      _loadSoundPreference();
    });
  }

  void _handleForegroundServiceState() {
    if (mounted) {
      setState(
        () => _foregroundServiceRunning =
            ForegroundServiceController.running.value,
      );
    }
  }

  Future<void> _setFeedScope(PigeonFeedScope scope) async {
    final api = _api;
    if (api == null) return;
    try {
      await api.setFeedScope(scope);
      final posts = await api.getFeed();
      if (!mounted) return;
      setState(() {
        _feedScope = api.feedScope ?? scope;
        _posts
          ..clear()
          ..addAll(posts);
      });
    } catch (error) {
      _showMessage('Não foi possível carregar este feed: $error');
    }
  }

  void _setShowBadges(bool show) {
    setState(() => _showBadges = show);
  }

  Future<void> _initialize() async {
    _refreshTimer?.cancel();
    final moduleState = context.read<ModuleState>();
    final moduleId = moduleState.moduleIdFor(EnxModule.pigeon);
    if (moduleId == null || moduleId.trim().isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Entre novamente no módulo Pigeon para validar a sessão.';
        });
      }
      return;
    }

    final previousApi = _api;
    if (previousApi != null) await previousApi.dispose();
    final api = PigeonApi();
    _api = api;
    try {
      await api.initialize(
        moduleId,
        publicId: context.read<AuthState>().publicId,
        sessionCookie: moduleState.sessionCookieFor(EnxModule.pigeon),
      );
      await _loadRemoteData();
      _refreshTimer = Timer.periodic(
        const Duration(seconds: 20),
        (_) => _loadRemoteData(),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadSoundPreference() async {
    try {
      final enabled = await PigeonNotificationSound.isEnabled();
      if (mounted) setState(() => _notificationSoundEnabled = enabled);
    } catch (_) {}
  }

  Future<void> _refreshForegroundService() async {
    try {
      final running = await ForegroundServiceController.isRunning;
      if (mounted) setState(() => _foregroundServiceRunning = running);
    } catch (error) {
      debugPrint('Não foi possível consultar o rádio PTT: $error');
    }
  }

  Future<void> _toggleForegroundService() async {
    if (_foregroundServiceBusy) return;
    setState(() => _foregroundServiceBusy = true);
    try {
      if (_foregroundServiceRunning) {
        await ForegroundServiceController.stop();
      } else {
        final started = await ForegroundServiceController.start(
          notificationTitle: 'enxOS • PTT/POP (\$0)',
          notificationText: 'Serviço enxOS em segundo plano ativo',
        );
        if (!started && mounted) {
          _showMessage('Permita notificações para ativar o rádio em segundo plano.');
        }
      }
      await _refreshForegroundService();
    } catch (error) {
      if (mounted) _showMessage('Não foi possível alterar o rádio: $error');
    } finally {
      if (mounted) setState(() => _foregroundServiceBusy = false);
    }
  }

  Future<void> _loadRemoteData() async {
    final api = _api;
    if (api == null || _isRefreshing) return;
    _isRefreshing = true;
    try {
      final results = await Future.wait<Object>([
        api.getInbox(),
        api.getContacts(),
        api.getFeed(),
      ]);
      final ownProfile = await api.getOwnProfile();
      if (!mounted) return;
      final hadLoadedData = _hasLoadedData;
      final previousMessageIds = {
        for (final conversation in _conversations)
          conversation.profile.id: conversation.latestMessageId,
      };
      final refreshedConversations = results[0] as List<PigeonConversation>;
      final refreshedPosts = results[2] as List<PigeonFeedPost>;
      final hasNewIncoming =
          hadLoadedData &&
          refreshedConversations.any(
            (conversation) =>
                !conversation.latestMessageIsMine &&
                conversation.latestMessageId != null &&
                previousMessageIds[conversation.profile.id] !=
                    conversation.latestMessageId,
          );
      final previousTopPostId = _posts.isEmpty ? null : _posts.first.postId;
      final hasNewPost =
          hadLoadedData &&
          refreshedPosts.isNotEmpty &&
          previousTopPostId != null &&
          refreshedPosts.first.postId != previousTopPostId &&
          refreshedPosts.first.author.id != _currentUser?.id;
      setState(() {
        _conversations
          ..clear()
          ..addAll(refreshedConversations);
        _contacts
          ..clear()
          ..addAll(results[1] as List<PigeonProfile>);
        _posts
          ..clear()
          ..addAll(refreshedPosts);
        _feedScope = api.feedScope ?? _feedScope;
        _currentUser = ownProfile;
        _showBadges = ownProfile.showBadges;
        _loadError = null;
        _isLoading = false;
        _hasLoadedData = true;
      });
      if ((hasNewIncoming || hasNewPost) && _notificationSoundEnabled) {
        try {
          await PigeonNotificationSound.playPreview();
        } catch (_) {}
      }
      final active = _activeChat;
      if (active != null) await _loadChatMessages(active);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (!_hasLoadedData) _loadError = error.toString();
      });
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _loadChatMessages(PigeonConversation conversation) async {
    final api = _api;
    if (api == null) return;
    final messages = await api.getMessages(conversation.profile.id);
    if (!mounted) return;
    setState(() {
      conversation.messages
        ..clear()
        ..addAll(messages);
      conversation.unreadCount = 0;
      if (messages.isNotEmpty) {
        final latest = messages.last;
        final preview = switch (latest.type) {
          PigeonMessageType.ptt => 'PTT enviado',
          PigeonMessageType.image => 'Imagem',
          PigeonMessageType.text => latest.body,
        };
        conversation
          ..lastMessage = latest.isMine ? 'Você: $preview' : preview
          ..timeLabel = latest.timeLabel
          ..latestMessageId = latest.id
          ..latestMessageIsMine = latest.isMine;
      } else {
        conversation
          ..lastMessage = ''
          ..timeLabel = ''
          ..latestMessageId = null
          ..latestMessageIsMine = false;
      }
    });
  }

  Future<void> _retryInitialization() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    await _initialize();
  }

  void _handleTabChange() {
    if (mounted && _tabIndex != _tabController.index) {
      setState(() => _tabIndex = _tabController.index);
    }
  }

  @override
  void dispose() {
    ForegroundServiceController.running.removeListener(
      _handleForegroundServiceState,
    );
    _router?.removeListener(_onGiftReturn);
    _refreshTimer?.cancel();
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    _searchController.dispose();
    final api = _api;
    if (api != null) unawaited(api.dispose());
    super.dispose();
  }

  bool _matches(String value) =>
      value.toLowerCase().contains(_searchQuery.trim().toLowerCase());

  List<PigeonConversation> get _visibleConversations => _conversations
      .where(
        (conversation) => _matches(
          '${conversation.profile.name} ${conversation.profile.id} '
          '${conversation.lastMessage}',
        ),
      )
      .toList(growable: false);

  List<PigeonProfile> get _visibleContacts => _contacts
      .where(
        (contact) => _matches('${contact.name} ${contact.id} ${contact.bio}'),
      )
      .toList(growable: false);

  List<PigeonFeedPost> get _visiblePosts => _posts
      .where((post) => _matches('${post.author.name} ${post.content}'))
      .toList(growable: false);

  Future<void> _openConversation(PigeonConversation conversation) async {
    setState(() {
      _activeChat = conversation;
    });
    try {
      await _loadChatMessages(conversation);
    } catch (error) {
      _showMessage('Não foi possível carregar as mensagens: $error');
    }
  }

  void _openContact(PigeonProfile contact) {
    final existing = _conversations.where(
      (conversation) => conversation.profile.id == contact.id,
    );
    final conversation = existing.isNotEmpty
        ? existing.first
        : PigeonConversation(profile: contact, lastMessage: '', timeLabel: '');
    if (existing.isEmpty) _conversations.insert(0, conversation);
    _openConversation(conversation);
  }

  Future<void> _sendMessage(String body) async {
    final api = _api;
    final conversation = _activeChat;
    if (api == null || conversation == null) {
      throw const PigeonApiException('A conversa não está disponível.');
    }
    await api.sendMessage(to: conversation.profile.id, content: body);
    if (!mounted) return;
    const timeLabel = 'Agora mesmo';
    setState(() {
      conversation.messages.add(
        PigeonChatMessage(body: body, isMine: true, timeLabel: timeLabel),
      );
      conversation
        ..lastMessage = 'Você: $body'
        ..timeLabel = timeLabel
        ..latestMessageId = null
        ..latestMessageIsMine = true;
      _conversations.remove(conversation);
      _conversations.insert(0, conversation);
    });
    unawaited(_refreshSentMessages(conversation));
  }

  Future<void> _sendImageMessage(String imageDataUri) async {
    final api = _api;
    final conversation = _activeChat;
    if (api == null || conversation == null) {
      throw const PigeonApiException('A conversa não está disponível.');
    }
    await api.sendImageMessage(
      to: conversation.profile.id,
      imageDataUri: imageDataUri,
    );
    await _loadChatMessages(conversation);
  }

  Future<void> _sendPttMessage(String filePath) async {
    final api = _api;
    final conversation = _activeChat;
    if (api == null || conversation == null) {
      throw const PigeonApiException('A conversa indisponível ;/');
    }
    await api.sendPttMessage(
      to: conversation.profile.id,
      filePath: filePath,
    );
    await _loadChatMessages(conversation);
  }

  Future<void> _refreshSentMessages(PigeonConversation conversation) async {
    try {
      await _loadChatMessages(conversation);
    } catch (_) {
      _showMessage(
        'Mensagem enviada; não foi possível atualizar o histórico agora.',
      );
    }
  }

  Future<void> _renameContact(String newName) async {
    final api = _api;
    final conversation = _activeChat;
    if (api == null || conversation == null) return;
    await api.renameContact(id: conversation.profile.id, name: newName);
    if (!mounted) return;
    final renamed = _copyProfile(conversation.profile, name: newName);
    final replacement = PigeonConversation(
      profile: renamed,
      lastMessage: conversation.lastMessage,
      timeLabel: conversation.timeLabel,
      unreadCount: conversation.unreadCount,
      latestMessageId: conversation.latestMessageId,
      latestMessageIsMine: conversation.latestMessageIsMine,
      messages: conversation.messages,
    );
    setState(() {
      final contactIndex = _contacts.indexWhere(
        (contact) => contact.id == renamed.id,
      );
      if (contactIndex >= 0) _contacts[contactIndex] = renamed;
      final index = _conversations.indexOf(conversation);
      if (index >= 0) _conversations[index] = replacement;
      _activeChat = replacement;
    });
  }

  Future<void> _deleteConversation() async {
    final api = _api;
    final conversation = _activeChat;
    if (api == null || conversation == null) return;
    await api.deleteConversation(conversation.profile.id);
    if (!mounted) return;
    setState(() => _activeChat = null);
    await _loadRemoteData();
  }

  Future<void> _showContactProfile(PigeonProfile profile) async {
    final api = _api;
    if (api == null) return;
    try {
      final remoteProfile = await api.getContactProfile(profile);
      if (!mounted) return;
      final palette = EnxosTheme.paletteOf(context);
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: palette.modal,
        showDragHandle: true,
        builder: (_) => PigeonContactProfileSheet(
          profile: remoteProfile,
          primary: _primary,
          palette: palette,
        ),
      );
    } catch (error) {
      _showMessage('Não foi possível carregar o perfil: $error');
    }
  }

  Future<void> _openProfile() async {
    final api = _api;
    final profile = _currentUser;
    if (api == null || profile == null) return;
    final updated = await Navigator.of(context).push<PigeonProfile>(
      MaterialPageRoute<PigeonProfile>(
        builder: (_) => PigeonProfileScreen(
          profile: profile,
          api: api,
          badges: profile.badges,
          feedScope: _feedScope,
          showBadges: _showBadges,
          onFeedScopeChanged: _setFeedScope,
          onShowBadgesChanged: _setShowBadges,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _currentUser = updated);
    }
  }

  Future<void> _addContact() async {
    final palette = EnxosTheme.paletteOf(context);
    final details = await showDialog<({String id, String name})>(
      context: context,
      builder: (_) => PigeonAddContactDialog(palette: palette),
    );
    if (details == null) return;
    try {
      await _requireApi().addContact(id: details.id, name: details.name);
      await _loadRemoteData();
      _showMessage('Contato adicionado.');
    } catch (error) {
      _showMessage('Não foi possível adicionar o contato: $error');
    }
  }

  Future<void> _createPost(String content, String? imageDataUri) async {
    final api = _api;
    if (api == null) return;
    try {
      await api.createPost(content, imageDataUri: imageDataUri);
      final posts = await api.getFeed();
      if (mounted)
        setState(() {
          _posts
            ..clear()
            ..addAll(posts);
        });
    } catch (error) {
      _showMessage('Não foi possível publicar: $error');
    }
  }

  Future<void> _toggleLike(PigeonFeedPost post) async {
    final api = _api;
    final postId = post.postId;
    if (api == null || postId == null) return;
    try {
      await api.toggleLike(postId);
      final posts = await api.getFeed();
      if (mounted)
        setState(() {
          _posts
            ..clear()
            ..addAll(posts);
        });
    } catch (error) {
      _showMessage('Não foi possível atualizar a curtida: $error');
    }
  }

  Future<void> _editPost(PigeonFeedPost post, String content) async {
    final api = _api;
    final postId = post.postId;
    if (api == null || postId == null) {
      throw const PigeonApiException('A publicação não está disponível.');
    }
    await api.editPost(postId: postId, content: content);
    final posts = await api.getFeed();
    if (mounted)
      setState(() {
        _posts
          ..clear()
          ..addAll(posts);
      });
  }

  Future<void> _deletePost(PigeonFeedPost post) async {
    final api = _api;
    final postId = post.postId;
    if (api == null || postId == null) {
      throw const PigeonApiException('A publicação não está disponível.');
    }
    await api.deletePost(postId);
    final posts = await api.getFeed();
    if (mounted)
      setState(() {
        _posts
          ..clear()
          ..addAll(posts);
      });
  }

  void _onGiftReturn() {
    final route = _router?.active;
    if (route == null || route.module != EnxModule.pigeon) return;

    if (route.action == 'gift-sheet') {
      final postId = int.tryParse(route.params['gift_post'] ?? '');
      _router?.clearActive();
      if (postId == null || postId <= 0) return;
      PigeonFeedPost? post;
      for (final item in _posts) {
        if (item.postId == postId) {
          post = item;
          break;
        }
      }
      if (post == null) return;
      unawaited(_openGiftChoice(post));
      return;
    }

    if (route.action != 'gift-seal') return;
    final postId = int.tryParse(
      route.params['gift_post'] ?? route.returnRef ?? '',
    );
    final pixel = (route.params['image_pixel'] ?? '').trim();
    final idaction = (route.params['idaction'] ?? '').trim();
    final source = route.params['source'] == 'inventory' ? 'inventory' : 'buy';
    _router?.clearActive();
    if (postId == null || postId <= 0) {
      _showMessage('O retorno do presente não trouxe um id_post válido.');
      return;
    }
    if (pixel.isEmpty) {
      _showMessage(
        'O retorno do pagamento não trouxe o imagepixel do presente.',
      );
      return;
    }
    unawaited(
      _sealGift(
        postId: postId,
        imagePixel: pixel,
        idaction: idaction,
        source: source,
      ).catchError((Object error) {
        _showMessage('Não foi possível registrar o presente: $error');
      }),
    );
  }

  Future<void> _giftPost(PigeonFeedPost post) async {
    final postId = post.postId;
    if (postId == null || postId <= 0) {
      _showMessage('A publicação não está disponível.');
      return;
    }

    final unlocked = context.read<ModuleState>().isUnlocked(EnxModule.actionHash);
    if (!unlocked) {
      await context.read<EnxRouter>().open(
        EnxRoute(
          module: EnxModule.actionHash,
          action: 'unlock',
          params: {
            'return': 'pigeon',
            'return_ref': 'gift',
            'gift_post': '$postId',
            'after_unlock': 'gift-sheet',
          },
        ),
      );
      return;
    }

    await _openGiftChoice(post);
  }

  Future<void> _openGiftChoice(PigeonFeedPost post) async {
    final postId = post.postId;
    if (!mounted || postId == null || postId <= 0) return;
    final palette = EnxosTheme.paletteOf(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.modal,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _PigeonGiftSheet(
        giftCount: post.giftCount,
        primary: _primary,
        palette: palette,
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'buy') {
      await _giftFromStore(post);
    } else {
      await _giftFromInventory(post);
    }
  }

  Future<void> _giftFromStore(PigeonFeedPost post) async {
    final postId = post.postId;
    if (postId == null || postId <= 0) return;
    final items = await _loadObjAh(store: true);
    if (!mounted || items == null) return;
    final item = await _pickObjAh(
      items,
      title: 'Comprar obj.ah',
      empty: 'A loja ActionHash não tem obj.ah com imagepixel.',
    );
    if (!mounted || item == null) return;
    final buyer = (context.read<AuthState>().publicId ?? '').trim();
    final giftOwner = await _resolveGiftOwner(post);
    if (!mounted) return;
    final seller = item.owner.trim();
    final value = item.salePrice.trim();
    final pixel = (item.imagePixel ?? '').trim();
    if (!_isPublicId(buyer) ||
        !_isPublicId(seller) ||
        value.isEmpty ||
        pixel.isEmpty) {
      _showMessage('Compra incompleta. Confere id, preço e imagepixel.');
      return;
    }
    if (giftOwner == null) {
      _showMessage(
        'Não foi possível obter o id_pub do autor para concluir a compra.',
      );
      return;
    }
    await context.read<EnxRouter>().open(
      EnxRoute(
        module: EnxModule.freeMarket,
        action: 'checkout',
        params: {
          'buyer': buyer,
          'seller': seller,
          'value': value,
          'price': value,
          'idaction': item.idaction,
          'planted': item.planted ?? '',
          'kind': 'objah',
          'return': 'pigeon',
          'return_ref': '$postId',
          'gift_post': '$postId',
          'gift_owner': giftOwner,
          'author_pru': post.author.id.trim(),
          'image_pixel': pixel,
          'source': 'buy',
        },
      ),
    );
  }

  Future<void> _giftFromInventory(PigeonFeedPost post) async {
    final postId = post.postId;
    if (postId == null || postId <= 0) return;

    final giftOwner = await _resolveGiftOwner(post);
    if (!mounted) return;
    if (giftOwner == null) {
      _showMessage(
        'Não foi possível obter o id_pub do autor para transferir o obj.ah.',
      );
      return;
    }
    if (giftOwner == (context.read<AuthState>().publicId ?? '').trim()) {
      _showMessage('O ActionHash não permite transferir um obj.ah para si.');
      return;
    }

    final items = await _loadObjAh(store: false);
    if (!mounted || items == null) return;

    final ready = items.where((item) {
      final pixel = (item.imagePixel ?? '').trim();
      final executes = item.executes.trim().toLowerCase();
      return pixel.isNotEmpty &&
          item.idaction.trim().isNotEmpty &&
          item.transferable &&
          !item.used &&
          (executes.isEmpty || executes == 'none');
    }).toList(growable: false);

    final item = await _pickObjAh(
      ready,
      title: 'Do inventário',
      empty: 'Nenhum obj.ah livre, transferível, com idaction e imagepixel.',
    );
    if (!mounted || item == null) return;

    final pixel = (item.imagePixel ?? '').trim();
    if (pixel.isEmpty) {
      _showMessage('Este obj.ah não tem imagepixel.');
      return;
    }
    final idaction = item.idaction.trim();
    if (idaction.isEmpty) {
      _showMessage('Este obj.ah não tem idaction válido.');
      return;
    }

    try {
      await _sealGift(
        postId: postId,
        imagePixel: pixel,
        idaction: idaction,
        source: 'inventory',
      );
    } catch (error) {
      _showMessage('Não foi possível registrar o presente no Pigeon: $error');
      return;
    }

    try {
      await _actionHashRepository().setExecutes(
        idaction: idaction,
        executes: 'transation',
        newOwner: giftOwner,
        asGift: true,
        giftPost: postId,
        giftSource: 'inventory',
      );
      if (!mounted) return;
      _showMessage('Presente selado e transferência pedida ao ActionHash.');
    } catch (error) {
      _showMessage(
        'O selo foi registrado no Pigeon, mas a transferência ActionHash '
        'falhou: $error. Confira o ActionHash antes de tentar novamente.',
      );
    }
  }

  Future<String?> _resolveGiftOwner(PigeonFeedPost post) async {
    final author = post.author;
    final feedPubId = (post.authorPubId ?? '').trim();
    if (_isPublicId(feedPubId)) return feedPubId;

    final knownId = (author.idPub ?? '').trim();
    if (_isPublicId(knownId)) return knownId;
    final isOwnProfile = _currentUser?.id.trim() == author.id.trim();
    final sessionPub = (context.read<AuthState>().publicId ?? '').trim();
    if (isOwnProfile && _isPublicId(sessionPub)) return sessionPub;
    for (final contact in _contacts) {
      if (contact.id == author.id) {
        final contactId = (contact.idPub ?? '').trim();
        if (_isPublicId(contactId)) return contactId;
        break;
      }
    }

    final api = _api;
    if (api == null) return null;
    try {
      final profile = await api.getContactProfile(author);
      final resolvedId = (profile.idPub ?? '').trim();
      return _isPublicId(resolvedId) ? resolvedId : null;
    } catch (error) {
      _showMessage('Não foi possível carregar o id_pub do autor: $error');
      return null;
    }
  }

  bool _isPublicId(String value) => RegExp(r'^\d{12}$').hasMatch(value);

  Future<List<ObjAhItem>?> _loadObjAh({required bool store}) async {
    try {
      final lists = await _actionHashRepository().fetchActionHashRows();
      final rows = store ? lists.store : lists.inventory;
      return rows
          .map(ObjAhItem.fromCacheRow)
          .where((item) => (item.imagePixel ?? '').trim().isNotEmpty)
          .toList(growable: false);
    } catch (error) {
      _showMessage('$error');
      return null;
    }
  }

  CacheActionHashRepository _actionHashRepository() {
    final moduleState = context.read<ModuleState>();
    return CacheActionHashRepository(
      cookie: () => moduleState.sessionCookieFor(EnxModule.actionHash),
    );
  }

  Future<ObjAhItem?> _pickObjAh(
    List<ObjAhItem> items, {
    required String title,
    required String empty,
  }) async {
    if (items.isEmpty) {
      _showMessage(empty);
      return null;
    }
    final palette = EnxosTheme.paletteOf(context);
    return showModalBottomSheet<ObjAhItem>(
      context: context,
      backgroundColor: palette.modal,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: 420,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: items.length,
                  itemBuilder: (_, index) {
                    final item = items[index];
                    return Material(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.pop(sheetContext, item),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: PixelImage(imagePixel: item.imagePixel),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                item.salePrice,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sealGift({
    required int postId,
    required String imagePixel,
    required String idaction,
    required String source,
  }) async {
    final api = _api;
    if (api == null) {
      _showMessage('Sessão Pigeon encerrada.');
      return;
    }
    await api.giftPost(
      postId: postId,
      imagePixel: imagePixel,
      idaction: idaction,
      source: source,
    );
    final posts = await api.getFeed();
    if (!mounted) return;
    setState(() {
      _posts
        ..clear()
        ..addAll(posts);
    });
  }

  Future<void> _reportPost(PigeonFeedPost post, String reason) async {
    final api = _api;
    final postId = post.postId;
    if (api == null || postId == null) {
      throw const PigeonApiException('A publicação não está disponível.');
    }
    await api.reportPost(postId: postId, reason: reason);
    _showMessage('Denúncia enviada.');
  }

  Future<List<PigeonPttGroup>> _loadPttGroups() => _requireApi().getPttGroups();

  Future<void> _createPttGroup(String name, List<String> memberIds) =>
      _requireApi().createPttGroup(name: name, memberIds: memberIds);

  Future<void> _addPttMembers(int groupId, List<String> memberIds) =>
      _requireApi().addPttGroupMembers(
        groupId: groupId,
        memberIds: memberIds,
      );

  Future<void> _leavePttGroup(int groupId) =>
      _requireApi().leavePttGroup(groupId);

  Future<void> _blockPttGroup(int groupId, bool blocked) =>
      _requireApi().blockPttGroup(groupId, blocked);

  Future<void> _sendGroupPtt(int groupId, String filePath) =>
      _requireApi().sendGroupPtt(groupId: groupId, filePath: filePath);

  Future<PigeonGroupBeep?> _getNextGroupPtt(int groupId) =>
      _requireApi().getNextGroupPtt(groupId);

  Future<void> _acknowledgeGroupPtt(int groupId, int beepId) =>
      _requireApi().acknowledgeGroupPtt(groupId: groupId, beepId: beepId);

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  PigeonApi _requireApi() {
    final api = _api;
    if (api == null) {
      throw const PigeonApiException('Sessão Pigeon não inicializada.');
    }
    return api;
  }

  PigeonProfile _copyProfile(PigeonProfile profile, {String? name}) =>
      PigeonProfile(
        id: profile.id,
        name: name ?? profile.name,
        bio: profile.bio,
        isOnline: profile.isOnline,
        verification: profile.verification,
        avatarUrl: profile.avatarUrl,
        isBlocked: profile.isBlocked,
        lastSeen: profile.lastSeen,
        showBadges: profile.showBadges,
        badges: profile.badges,
      );

  Widget _loadingOrError(EnxosPalette palette) {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: _primary));
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, color: palette.textMuted, size: 34),
            const SizedBox(height: 12),
            Text(
              _loadError ?? 'Não foi possível carregar o Pigeon.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _retryInitialization,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EnxosTheme.paletteOf(context);
    final activeChat = _activeChat;
    final currentUser = _currentUser;

    return EnxosShell(
      module: EnxModule.pigeon,
      onLauncherTap: widget.onLauncherTap,
      extraActionLabel: activeChat == null
          ? 'Bloquear módulo'
          : 'Voltar às mensagens',
      extraActionIcon: activeChat == null
          ? Icons.lock_outline
          : Icons.arrow_back,
      onExtraAction: activeChat == null
          ? () => Navigator.of(context).pop()
          : () => setState(() => _activeChat = null),
      headerActions: [
        if (ForegroundServiceController.isSupported)
          IconButton(
            tooltip: _foregroundServiceRunning
                ? 'Desativar rádio PTT em segundo plano'
                : 'Ativar rádio PTT em segundo plano',
            visualDensity: VisualDensity.compact,
            onPressed:
                _foregroundServiceBusy ? null : _toggleForegroundService,
            icon: Icon(
              _foregroundServiceRunning
                  ? Icons.phone_android
                  : Icons.phonelink_off_outlined,
              color: palette.textPrimary,
            ),
          ),
        if (currentUser != null)
          IconButton(
            tooltip: 'Editar perfil',
            visualDensity: VisualDensity.compact,
            onPressed: _openProfile,
            icon: PigeonAvatar(
              profile: currentUser,
              primary: _primary,
              palette: palette,
              radius: 16,
            ),
          ),
      ],
      child: !_hasLoadedData || currentUser == null
          ? _loadingOrError(palette)
          : activeChat != null
          ? ChatDetailView(
              key: ValueKey(activeChat.profile.id),
              conversation: activeChat,
              primary: _primary,
              palette: palette,
              onBack: () => setState(() => _activeChat = null),
              onProfileTap: _showContactProfile,
              onSendMessage: _sendMessage,
              onSendImage: _sendImageMessage,
              onSendPtt: _sendPttMessage,
              onRenameContact: _renameContact,
              onDeleteConversation: _deleteConversation,
            )
          : Column(
              children: [
                PigeonTabBar(
                  controller: _tabController,
                  primary: _primary,
                  palette: palette,
                ),
                const SizedBox(height: 8),
                PigeonSearchBar(
                  controller: _searchController,
                  primary: _primary,
                  palette: palette,
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Stack(
                    children: [
                      // Usamos Offstage ou mantemos a árvore de abas viva para o PTT continuar executando globalmente
                      TabBarView(
                        controller: _tabController,
                        physics: const NeverScrollableScrollPhysics(), // Opcional: evita descarte por gestos indesejados se preferir manter o estado consistente
                        children: [
                          MessagesTab(
                            conversations: _visibleConversations,
                            primary: _primary,
                            palette: palette,
                            onConversationTap: _openConversation,
                            onProfileTap: _showContactProfile,
                          ),
                          ContactsTab(
                            contacts: _visibleContacts,
                            primary: _primary,
                            palette: palette,
                            onContactTap: _openContact,
                            onProfileTap: _showContactProfile,
                          ),
                          FeedTab(
                            posts: _visiblePosts,
                            currentUser: currentUser,
                            primary: _primary,
                            palette: palette,
                            onCreatePost: _createPost,
                            onLikePost: _toggleLike,
                            onContactAuthor: _openContact,
                            onProfileAuthor: _showContactProfile,
                            onEditPost: _editPost,
                            onDeletePost: _deletePost,
                            onReportPost: _reportPost,
                            onGiftPost: _giftPost,
                          ),
                          // PttTab globalizado e mantido ativo no contexto principal
                          PttTab(
                            contacts: _visibleContacts,
                            primary: _primary,
                            palette: palette,
                            active: _hasLoadedData,
                            onLoadGroups: _loadPttGroups,
                            onCreateGroup: _createPttGroup,
                            onAddMembers: _addPttMembers,
                            onLeaveGroup: _leavePttGroup,
                            onBlockGroup: _blockPttGroup,
                            onSendPtt: _sendGroupPtt,
                            onGetNextPtt: _getNextGroupPtt,
                            onAcknowledgePtt: _acknowledgeGroupPtt,
                          ),
                        ],
                      ),
                      if (_tabIndex == 0 || _tabIndex == 1)
                        Positioned(
                          bottom: 12,
                          right: 4,
                          child: PigeonFab(
                            primary: _primary,
                            onPressed: _addContact,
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

class _PigeonGiftSheet extends StatelessWidget {
  const _PigeonGiftSheet({
    required this.giftCount,
    required this.primary,
    required this.palette,
  });

  final int giftCount;
  final Color primary;
  final EnxosPalette palette;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Presentear',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              giftCount == 0
                  ? 'Este post ainda não recebeu obj.ah.'
                  : '$giftCount obj.ah neste post. Quem deu não aparece.',
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            _GiftChoice(
              icon: Icons.storefront_outlined,
              title: 'Comprar obj.ah',
              subtitle: 'Loja ActionHash. O pagamento segue no FreeMarket.',
              primary: primary,
              palette: palette,
              onTap: () => Navigator.pop(context, 'buy'),
            ),
            const SizedBox(height: 8),
            _GiftChoice(
              icon: Icons.inventory_2_outlined,
              title: 'Do inventário',
              subtitle: 'Transfere um obj.ah que já é seu. Sem mostrar o nome.',
              primary: primary,
              palette: palette,
              onTap: () => Navigator.pop(context, 'inventory'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GiftChoice extends StatelessWidget {
  const _GiftChoice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.primary,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color primary;
  final EnxosPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: palette.textMuted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}