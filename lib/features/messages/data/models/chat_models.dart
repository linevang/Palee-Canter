class ChatGroupSummary {
  const ChatGroupSummary({
    required this.id,
    required this.groupType,
    this.classId,
    required this.name,
    this.avatarUrl,
    this.lastMessagePreview,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.canRename = false,
  });

  final String id;
  final String groupType; // 'class' or 'staff'
  final String? classId;
  final String name;
  final String? avatarUrl;
  final String? lastMessagePreview;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool canRename;

  bool get isStaff => groupType == 'staff';
}

class SharedPostPreview {
  const SharedPostPreview({
    required this.id,
    required this.authorName,
    this.content,
    this.imageUrl,
  });

  final String id;
  final String authorName;
  final String? content;
  final String? imageUrl;
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.groupId,
    required this.senderId,
    required this.senderName,
    this.senderAvatarUrl,
    required this.messageType,
    this.content,
    this.imageUrl,
    this.sharedPostId,
    this.sharedPost,
    required this.createdAt,
    this.isFailed = false,
    this.isPending = false,
  });

  final String id;
  final String groupId;
  final String senderId;
  final String senderName;
  final String? senderAvatarUrl;
  final String messageType; // 'text', 'image', 'post_share'
  final String? content;
  final String? imageUrl;
  final String? sharedPostId;
  final SharedPostPreview? sharedPost;
  final DateTime createdAt;
  final bool isFailed;
  final bool isPending;
}
