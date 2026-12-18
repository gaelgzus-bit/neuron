enum PigeonVerification { none, blue, system }

class PigeonProfile {
  const PigeonProfile({
    required this.name,
    required this.id,
    this.idPub,
    this.bio = '',
    this.isOnline = false,
    this.verification = PigeonVerification.none,
    this.avatarUrl,
    this.isBlocked = false,
    this.lastSeen,
  });

  final String name;
  final String id;
  final String? idPub;
  final String bio;
  final bool isOnline;
  final PigeonVerification verification;
  final String? avatarUrl;
  final bool isBlocked;
  final String? lastSeen;

  String get initial {
    final value = name.trim();
    return value.isEmpty ? '?' : value.substring(0, 1).toUpperCase();
  }
}

class PigeonChatMessage {
  const PigeonChatMessage({
    required this.body,
    required this.isMine,
    required this.timeLabel,
    this.id,
    this.isRead = false,
  });

  final String? id;
  final String body;
  final bool isMine;
  final String timeLabel;
  final bool isRead;
}

class PigeonConversation {
  PigeonConversation({
    required this.profile,
    required this.lastMessage,
    required this.timeLabel,
    this.unreadCount = 0,
    this.latestMessageId,
    this.latestMessageIsMine = false,
    List<PigeonChatMessage>? messages,
  }) : messages = messages ?? <PigeonChatMessage>[];

  final PigeonProfile profile;
  String lastMessage;
  String timeLabel;
  int unreadCount;
  String? latestMessageId;
  bool latestMessageIsMine;
  final List<PigeonChatMessage> messages;
}

/// Presente de um post. Sem autor: o feed não mostra quem deu.
class PigeonPostGift {
  const PigeonPostGift({
    required this.imagePixel,
    this.id,
  });

  final String? id;
  final String imagePixel;
}

class PigeonFeedPost {
  PigeonFeedPost({
    required this.author,
    required this.timeLabel,
    required this.content,
    required this.likes,
    required this.comments,
    this.postId,
    this.authorPubId,
    this.imageUrl,
    this.isLiked = false,
    List<PigeonPostGift>? gifts,
  }) : gifts = gifts ?? <PigeonPostGift>[];

  final int? postId;
  final PigeonProfile author;
  final String? authorPubId;
  final String timeLabel;
  final String content;
  final int comments;
  final String? imageUrl;
  int likes;
  bool isLiked;

  /// Imagepixels presenteadas neste post, em ordem. Sem nome de quem deu.
  final List<PigeonPostGift> gifts;

  int get giftCount => gifts.length;
}

class PigeonBeep {
  const PigeonBeep({required this.id, required this.fileUrl});

  final int id;
  final String fileUrl;
}
